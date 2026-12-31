CLASS zcl_acap_read DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_response,
        status       TYPE i,
        content_type TYPE string,
        body         TYPE string,
        "! Set when the page size the client asked for was applied
        applied      TYPE string,
        "! ETag of the entity of a single entity read
        etag         TYPE string,
        "! Last-Modified of the entity of a single entity read with @changedat
        modified     TYPE string,
        "! The raw bytes of a stream or of a binary $value, instead of body; with its Content-Disposition
        data         TYPE xstring,
        disposition  TYPE string,
      END OF ty_response.

    "! max_page_size: most rows of one response; more are reached through @odata.nextLink
    "! access: checks @auth of every entity read, parents and expanded children included; none refuses entities with @auth
    "! handlers, request: the after read handlers that fill virtual properties
    METHODS constructor
      IMPORTING max_page_size TYPE i DEFAULT 1000
                access        TYPE REF TO zcl_acap_access OPTIONAL
                handlers      TYPE zif_acap_handler=>ty_registrations OPTIONAL
                request       TYPE REF TO zif_axp_request OPTIONAL
                "! most rows all $expand of one read may fetch together
                max_expand_total TYPE i DEFAULT 100000.

    "! Reads what the resource and the query options ask for.
    "! page_size: the client's wish (Prefer: odata.maxpagesize), 0 for none
    METHODS read
      IMPORTING service       TYPE zif_acap_model=>ty_service
                resource      TYPE zif_acap_url=>ty_resource
                options       TYPE zif_acap_url=>ty_options
                ieee754       TYPE abap_bool
                page_size     TYPE i DEFAULT 0
                conditions    TYPE zcl_acap_condition=>ty_request OPTIONAL
      RETURNING VALUE(result) TYPE ty_response
      RAISING   zcx_axp_http_error.

    "! One row of an $apply result as JSON. prefix: the path so far, for grouped paths like Project/name
    CLASS-METHODS apply_json
      IMPORTING columns       TYPE zcl_acap_apply=>ty_columns
                row           TYPE zcl_acap_apply=>ty_row
                prefix        TYPE string
                ieee754       TYPE abap_bool
      RETURNING VALUE(result) TYPE string.

  PRIVATE SECTION.
    DATA max_expand_total TYPE i.

    DATA virtuals TYPE REF TO zcl_acap_fragments.
    DATA expander TYPE REF TO zcl_acap_expand.

    DATA max_page_size TYPE i.

    DATA access TYPE REF TO zcl_acap_access.

    DATA handlers TYPE zif_acap_handler=>ty_registrations.

    DATA request TYPE REF TO zif_axp_request.

    "! The read of a resource that is not a navigation
    METHODS read_resolved
      IMPORTING service       TYPE zif_acap_model=>ty_service
                resource      TYPE zif_acap_url=>ty_resource
                options       TYPE zif_acap_url=>ty_options
                ieee754       TYPE abap_bool
                page_size     TYPE i
                conditions    TYPE zcl_acap_condition=>ty_request
                extra         TYPE string
                context_head  TYPE string
                link_name     TYPE string
      RETURNING VALUE(result) TYPE ty_response
      RAISING   zcx_axp_http_error.

    "! A collection with $apply: the rows are those of zcl_acap_apply
    METHODS read_apply
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                options       TYPE zif_acap_url=>ty_options
                extra         TYPE string
                ieee754       TYPE abap_bool
                page_size     TYPE i
                count_only    TYPE abap_bool
                context_head  TYPE string
                link_name     TYPE string
      RETURNING VALUE(result) TYPE ty_response
      RAISING   zcx_axp_http_error.

    "! The content of a stream of an entity with drafts. A draft has one of its own only after an upload; until then
    "! it shows the content of the active entity, unless its media type was emptied
    CLASS-METHODS draft_content
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                stream        TYPE zif_acap_model=>ty_field
                keys          TYPE zif_acap_url=>ty_keys
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE xstring
      RAISING   zcx_axp_http_error.

    "! (a,b,Items(x)) for the context URL
    CLASS-METHODS context_selection
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                options       TYPE zif_acap_url=>ty_options
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_read IMPLEMENTATION.

  METHOD constructor.
    me->max_page_size = max_page_size.
    me->max_expand_total = max_expand_total.
    me->access = COND #( WHEN access IS BOUND THEN access ELSE NEW zcl_acap_access( ) ).
    me->handlers = handlers.
    me->request = request.
    virtuals = NEW #( access = me->access handlers = handlers request = request ).
  ENDMETHOD.


  METHOD draft_content.
    DATA(where) = zcl_acap_query=>where_key( entity = entity keys = zcl_acap_draft_model=>own_keys( keys ) ).
    DATA(column) = stream-name.
    IF zcl_acap_draft_model=>is_draft( keys ) = abap_true.
      DATA(table) = to_upper( entity-draft-table ).
      SELECT SINGLE (column) FROM (table) WHERE (where) INTO @result.
      ASSIGN COMPONENT zcl_acap_draft_model=>has_active OF STRUCTURE row->* TO FIELD-SYMBOL(<has_active>).
      ASSIGN COMPONENT stream-media_type OF STRUCTURE row->* TO FIELD-SYMBOL(<media_type>).
      IF result IS NOT INITIAL OR <has_active> = abap_false OR <media_type> IS INITIAL.
        RETURN.
      ENDIF.
    ENDIF.
    table = to_upper( entity-source ).
    SELECT SINGLE (column) FROM (table) WHERE (where) INTO @result.
  ENDMETHOD.


  METHOD context_selection.
    DATA(items) = VALUE string_table( FOR n IN options-select ( entity-fields[ name = n ]-prop ) ).
    IF options-select IS NOT INITIAL.
      LOOP AT options-computed INTO DATA(item) WHERE shown = abap_true.
        APPEND item-name TO items.
      ENDLOOP.
    ENDIF.
    LOOP AT options-expand INTO DATA(expand) WHERE kind IS INITIAL.
      DATA(child) = service-entities[ name = zcl_acap_expand=>nav_of( entity = entity name = expand-name )-target ].
      DATA(inner) = context_selection( service = service entity = child
                                       options = zcl_acap_expand=>nested_options( expand = expand child = child service = service ) ).
      APPEND expand-name && COND string( WHEN inner IS INITIAL THEN `()` ELSE inner ) TO items.
    ENDLOOP.
    IF items IS NOT INITIAL.
      result = `(` && concat_lines_of( table = items sep = `,` ) && `)`.
    ENDIF.
  ENDMETHOD.


  METHOD read.
    expander = NEW #( access = access handlers = handlers request = request max_expand_total = max_expand_total ).
    DATA(entity) = service-entities[ name = resource-entity ].
    IF resource-nav IS INITIAL.
      result = read_resolved( service = service resource = resource options = options ieee754 = ieee754
                              page_size = page_size conditions = conditions extra = ``
                              context_head = entity-name link_name = entity-name ).
      RETURN.
    ENDIF.

    " Orders('A')/Items: the parent must exist; then it is a read of the children it owns
    DATA(composition) = zcl_acap_expand=>nav_of( entity = entity name = resource-nav ).
    access->check( entity = entity activity = zcl_acap_access=>activity-read ).
    DATA(writer) = NEW zcl_acap_write( service = service handlers = VALUE #( ) request = VALUE #( ) ).
    DATA(parent) = writer->fetch( entity = entity keys = resource-keys streams = abap_false ).
    IF parent IS BOUND AND access->sees( entity = entity service = service
                                         where  = zcl_acap_query=>where_key( entity = entity keys = resource-keys ) ) = abap_false.
      CLEAR parent.
    ENDIF.
    IF parent IS NOT BOUND.
      RAISE EXCEPTION zcx_axp_http_error=>not_found(
        message = |{ entity-name }{ zcl_acap_query=>key_text( entity = entity keys = resource-keys ) } does not exist| ).
    ENDIF.

    " Items('A')/Order: an association is one entity: the row the link fields point to, or no content
    IF line_exists( entity-associations[ name = resource-nav ] ).
      DATA(target) = service-entities[ name = composition-target ].
      DATA(visible) = access->restrict( entity = target service = service ).
      DATA(targets) = zcl_acap_query=>select_rows( entity = target
                                   names  = VALUE #( )
                                   where  = zcl_acap_query=>combine( first  = zcl_acap_query=>link_where( parent = entity composition = composition row = parent )
                                                     second = visible-where )
                                   filter = visible
                                   order  = zcl_acap_query=>order_by( entity = target orderby = VALUE #( ) )
                                   rows   = 1
                                   skip   = 0 ).
      FIELD-SYMBOLS <targets> TYPE STANDARD TABLE.
      ASSIGN targets->* TO <targets>.
      READ TABLE <targets> ASSIGNING FIELD-SYMBOL(<target_row>) INDEX 1.
      IF sy-subrc <> 0.
        RETURN VALUE #( status = 204 ).
      ENDIF.
      DATA(target_ref) = REF data( <target_row> ).
      result = read_resolved( service       = service
                              resource      = VALUE #( entity  = target-name
                                                       has_key = abap_true
                                                       keys    = writer->keys_of( entity = target row = target_ref )
                                                       depth   = resource-depth )
                              options       = options
                              ieee754       = ieee754
                              page_size     = 0
                              conditions    = conditions
                              extra         = ``
                              context_head  = target-name
                              link_name     = target-name ).
      RETURN.
    ENDIF.
    DATA(inner) = VALUE zif_acap_url=>ty_resource( entity   = composition-target
                                                   has_key  = resource-nav_has_key
                                                   keys     = resource-nav_keys
                                                   count    = resource-count
                                                   depth    = resource-depth ).
    result = read_resolved( service       = service
                            resource      = inner
                            options       = options
                            ieee754       = ieee754
                            page_size     = page_size
                            conditions    = conditions
                            extra         = zcl_acap_query=>link_where( parent = entity composition = composition row = parent )
                            context_head  = entity-name && zcl_acap_query=>key_text( entity = entity keys = resource-keys ) && `/` && resource-nav
                            link_name     = resource-nav ).
  ENDMETHOD.


  METHOD read_apply.
    DATA(page_cap) = COND i( WHEN entity-max_page_size > 0 THEN entity-max_page_size ELSE max_page_size ).
    DATA(page) = page_cap.
    IF page_size > 0 AND page_size < page.
      page = page_size.
    ENDIF.
    DATA(token) = options-skiptoken.
    DATA(take) = page.
    DATA(fetch) = page + 1.
    IF options-has_top = abap_true.
      DATA(limit) = nmax( val1 = options-top - token val2 = 0 ).
      IF limit <= page.
        take = limit.
        fetch = limit.
      ENDIF.
    ENDIF.
    IF count_only = abap_true.
      fetch = 0.
    ENDIF.

    DATA(applied) = NEW zcl_acap_apply( service = service entity = entity access = access )->run( VALUE #(
      apply   = options-apply
      extra   = extra
      context = substring_after( val = context_head sub = `$metadata#` )
      compute = options-apply_compute
      filter  = options-filter
      search  = options-search
      orderby = options-apply_orderby
      skip    = options-skip + token
      take    = fetch
      count   = xsdbool( options-count = abap_true OR count_only = abap_true ) ) ).
    IF count_only = abap_true.
      RETURN VALUE #( status = 200 content_type = `text/plain` body = |{ applied-total }| ).
    ENDIF.
    DATA(more) = xsdbool( lines( applied-rows ) > take ).
    IF more = abap_true.
      DELETE applied-rows FROM take + 1.
    ENDIF.

    " $select: names of the result, a grouped path by its first segment too
    DATA wanted TYPE string_table.
    DATA virtual_names TYPE string_table.
    DATA(all_shapes) = applied-shapes.
    IF options-apply_select IS NOT INITIAL AND condense( options-apply_select ) <> `*`.
      LOOP AT zcl_acap_url=>split_top( text = options-apply_select separator = `,` ) INTO DATA(selected_name).
        selected_name = condense( selected_name ).
        DATA(known) = abap_false.
        " a handler fills it, as without $apply; what describes a node of a tree comes from TopLevels
        IF applied-aggregated = abap_false AND line_exists( entity-fields[ prop = selected_name virtual = abap_true of_tree = abap_false ] ).
          APPEND entity-fields[ prop = selected_name ]-name TO virtual_names.
          known = abap_true.
        ENDIF.
        LOOP AT applied-shapes INTO DATA(shape).
          LOOP AT shape INTO DATA(column).
            IF column-name = selected_name OR substring_before( val = column-name sub = `/` ) = selected_name.
              known = abap_true.
            ENDIF.
          ENDLOOP.
        ENDLOOP.
        " with no rows at all there may be no shape to check against
        IF known = abap_false AND applied-shapes IS NOT INITIAL.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$select: the result of $apply has no property { selected_name }| ).
        ENDIF.
        APPEND selected_name TO wanted.
      ENDLOOP.
      LOOP AT applied-shapes ASSIGNING FIELD-SYMBOL(<shape>).
        LOOP AT <shape> INTO column.
          IF NOT line_exists( wanted[ table_line = column-name ] )
              AND NOT line_exists( wanted[ table_line = substring_before( val = column-name sub = `/` ) ] ).
            DELETE <shape> WHERE name = column-name.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
    ENDIF.

    " $expand and expand( ): the rows are still entities, so their links are known
    DATA(expands) = options-expand.
    IF applied-expand IS NOT INITIAL.
      DATA(text) = replace( val = applied-expand sub = `%` with = `%25` occ = 0 ).
      text = replace( val = text sub = `&` with = `%26` occ = 0 ).
      text = replace( val = text sub = `+` with = `%2B` occ = 0 ).
      DATA(more_expands) = zcl_acap_url=>parse_query( query_string = `$expand=` && text entity = entity )-expand.
      LOOP AT more_expands INTO DATA(expand).
        IF line_exists( expands[ name = expand-name ] ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$apply and $expand both expand { expand-name }| ).
        ENDIF.
        APPEND expand TO expands.
      ENDLOOP.
    ENDIF.
    DATA fragments TYPE string_table.
    DATA virtual_json TYPE string_table.
    IF ( expands IS NOT INITIAL OR virtual_names IS NOT INITIAL ) AND applied-rows IS NOT INITIAL.
      IF applied-aggregated = abap_true.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$expand needs entities, which are gone after an aggregation` ).
      ENDIF.
      DATA entities TYPE REF TO data.
      FIELD-SYMBOLS <entities> TYPE STANDARD TABLE.
      entities = zcl_acap_source=>table_of( entity ).
      ASSIGN entities->* TO <entities>.
      LOOP AT applied-rows INTO DATA(source_row).
        APPEND INITIAL LINE TO <entities> ASSIGNING FIELD-SYMBOL(<entity_row>).
        LOOP AT applied-hidden INTO DATA(hidden) WHERE name CP `$*`.
          ASSIGN COMPONENT hidden-slot OF STRUCTURE source_row TO FIELD-SYMBOL(<link>).
          ASSIGN COMPONENT substring( val = hidden-name off = 1 ) OF STRUCTURE <entity_row> TO FIELD-SYMBOL(<hidden>).
          IF sy-subrc = 0.
            <hidden> = <link>.
          ENDIF.
        ENDLOOP.
        " what $select leaves out may be what a link needs
        LOOP AT all_shapes[ source_row-xset ] INTO column.
          READ TABLE entity-fields INTO DATA(field) WITH KEY prop = column-name.
          " what the tree adds has no column
          IF sy-subrc <> 0 OR field-virtual = abap_true.
            CONTINUE.
          ENDIF.
          ASSIGN COMPONENT column-slot OF STRUCTURE source_row TO FIELD-SYMBOL(<from>).
          ASSIGN COMPONENT field-name OF STRUCTURE <entity_row> TO FIELD-SYMBOL(<to>).
          <to> = <from>.
        ENDLOOP.
      ENDLOOP.
      IF expands IS NOT INITIAL.
        fragments = expander->expand_rows( service = service entity = entity expands = expands rows = <entities> ieee754 = ieee754 ).
      ENDIF.
      IF virtual_names IS NOT INITIAL.
        virtual_json = virtuals->virtual_fragments( service = service entity = entity names = virtual_names rows = <entities> ieee754 = ieee754 ).
      ENDIF.
    ENDIF.

    " the context names the properties when they are not simply those of the entity
    DATA(names) = VALUE string_table( ).
    IF applied-aggregated = abap_true OR wanted IS NOT INITIAL.
      LOOP AT applied-shapes INTO shape.
        LOOP AT shape INTO column.
          DATA(shown) = COND string( WHEN column-name CS `/`
            THEN substring_before( val = column-name sub = `/` ) && `(` && substring_after( val = column-name sub = `/` ) && `)`
            ELSE column-name ).
          IF NOT line_exists( names[ table_line = shown ] ).
            APPEND shown TO names.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
      LOOP AT virtual_names INTO DATA(virtual_name).
        APPEND entity-fields[ name = virtual_name ]-prop TO names.
      ENDLOOP.
    ENDIF.
    DATA(body) = |\{"@odata.context":"{ context_head }{ COND string( WHEN names IS NOT INITIAL
                   THEN |({ concat_lines_of( table = names sep = `,` ) })| ) }"|.
    IF options-count = abap_true.
      body = body && COND string( WHEN ieee754 = abap_true THEN |,"@odata.count":"{ applied-total }"|
                                                           ELSE |,"@odata.count":{ applied-total }| ).
    ENDIF.
    DATA items TYPE string_table.
    LOOP AT applied-rows INTO source_row.
      DATA(row_index) = sy-tabix.
      DATA(json) = apply_json( columns = applied-shapes[ source_row-xset ] row = source_row prefix = `` ieee754 = ieee754 ).
      IF virtual_json IS NOT INITIAL.
        json = zcl_acap_fragments=>inject( json = json fragment = virtual_json[ row_index ] ).
      ENDIF.
      IF fragments IS NOT INITIAL.
        json = zcl_acap_fragments=>inject( json = json fragment = fragments[ row_index ] ).
      ENDIF.
      APPEND json TO items.
    ENDLOOP.
    body = body && `,"value":[` && concat_lines_of( table = items sep = `,` ) && `]`.
    IF more = abap_true.
      DATA(link) = |{ link_name }?{ options-link_base }{ COND string( WHEN options-link_base IS NOT INITIAL THEN `&` ) }$skiptoken={ token + take }|.
      body = body && |,"@odata.nextLink":"{ escape( val = link format = cl_abap_format=>e_json_string ) }"|.
    ENDIF.
    result = VALUE #( status       = 200
                      content_type = |application/json;odata.metadata=minimal{ COND string( WHEN ieee754 = abap_true THEN `;IEEE754Compatible=true` ) }|
                      body         = body && `}` ).
    IF page_size > 0 AND page_size <= page_cap.
      result-applied = |odata.maxpagesize={ page_size }|.
    ENDIF.
  ENDMETHOD.


  METHOD apply_json.
    DATA members TYPE string_table.
    DATA nested TYPE string_table.
    LOOP AT columns INTO DATA(column).
      IF prefix IS NOT INITIAL AND find( val = column-name sub = prefix ) <> 0.
        CONTINUE.
      ENDIF.
      DATA(rest) = substring( val = column-name off = strlen( prefix ) ).
      IF rest CS `/`.
        " a grouped path: one object per navigation property
        DATA(head) = substring_before( val = rest sub = `/` ).
        IF NOT line_exists( nested[ table_line = head ] ).
          APPEND head TO nested.
          APPEND |"{ head }":{ apply_json( columns = columns row = row prefix = |{ prefix }{ head }/| ieee754 = ieee754 ) }| TO members.
        ENDIF.
        CONTINUE.
      ENDIF.
      ASSIGN COMPONENT column-slot OF STRUCTURE row-missing TO FIELD-SYMBOL(<missing>).
      IF column-nullable = abap_true AND <missing> = abap_true.
        APPEND |"{ rest }":null| TO members.
        CONTINUE.
      ENDIF.
      ASSIGN COMPONENT column-slot OF STRUCTURE row TO FIELD-SYMBOL(<value>).
      DATA(field) = VALUE zif_acap_model=>ty_field( edm = column-edm prop = rest ).
      APPEND |"{ rest }":{ zcl_acap_json=>literal( field = field raw = <value> ieee754 = ieee754 ) }| TO members.
    ENDLOOP.
    result = `{` && concat_lines_of( table = members sep = `,` ) && `}`.
  ENDMETHOD.


  METHOD read_resolved.
    DATA(entity) = service-entities[ name = resource-entity ].
    access->check( entity = entity activity = zcl_acap_access=>activity-read ).
    DATA(prefix) = repeat( val = `../` occ = resource-depth - 1 ).
    DATA(json_type) = |application/json;odata.metadata=minimal{ COND string( WHEN ieee754 = abap_true THEN `;IEEE754Compatible=true` ) }|.
    " what is read: the entity, with a column for each path and count that the expressions of the request name
    DATA(source) = COND #( WHEN options-entity IS INITIAL THEN entity ELSE options-entity ).
    access->check_targets( service = service targets = options-targets ).

    DATA(filter) = VALUE zcl_acap_filter=>ty_filter( ).
    " with $apply the filter speaks of its result
    IF options-filter IS NOT INITIAL AND resource-has_key = abap_false AND options-apply IS INITIAL.
      filter = zcl_acap_reach=>filter( EXPORTING text = options-filter service = service computed = options-computed
                                       CHANGING  entity = source ).
    ENDIF.
    DATA(order) = zcl_acap_query=>order_by( entity = source orderby = options-orderby service = service ).
    DATA(joined) = zcl_acap_query=>joins( entity = source orderby = options-orderby service = service ).
    " with $apply the condition of the user is part of its input
    IF options-apply IS INITIAL.
      filter = access->restrict( entity = entity service = service base = filter ).
      access->check_order( service = service entity = entity orderby = options-orderby ).
    ENDIF.

    " $search over the searchable fields, and what a navigation adds
    DATA(restriction) = extra.
    IF options-search IS NOT INITIAL AND resource-has_key = abap_false AND options-apply IS INITIAL.
      filter = zcl_acap_search=>add( entity = entity service = service search = options-search filter = filter ).
    ENDIF.

    " a collection has no ETag and no date: * matches it, a tag does not
    IF resource-has_key = abap_false.
      zcl_acap_condition=>check( conditions = VALUE #( if_match = conditions-if_match ) exists = abap_true ).
      IF condense( conditions-if_none_match ) = `*`.
        RETURN VALUE #( status = 304 ).
      ENDIF.
    ENDIF.

    IF options-apply IS NOT INITIAL.
      IF resource-has_key = abap_true.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$apply belongs to a collection` ).
      ENDIF.
      result = read_apply( service = service entity = entity options = options extra = extra ieee754 = ieee754
                           page_size = page_size count_only = resource-count
                           context_head = |{ prefix }$metadata#{ context_head }| link_name = link_name ).
      RETURN.
    ENDIF.

    IF resource-count = abap_true.
      RETURN VALUE #( status = 200 content_type = `text/plain`
                      body = |{ zcl_acap_query=>count_rows( entity = source filter = filter extra = restriction ) }| ).
    ENDIF.

    " names of the properties in the context URL
    DATA(selected) = context_selection( service = service entity = entity options = options ).

    IF resource-has_key = abap_true.
      DATA(names) = COND string_table( WHEN resource-property IS NOT INITIAL
                                       THEN VALUE #( ( resource-property ) )
                                       ELSE zcl_acap_expand=>with_links( entity = entity options = options ) ).
      " a stream comes with the fields that hold its media type and file name
      READ TABLE entity-streams INTO DATA(stream) WITH KEY name = resource-property.
      DATA(is_stream) = xsdbool( sy-subrc = 0 AND resource-property IS NOT INITIAL ).
      IF is_stream = abap_true.
        APPEND stream-media_type TO names.
        IF stream-file_name IS NOT INITIAL.
          APPEND stream-file_name TO names.
        ENDIF.
        " with drafts the content is read from its table, once it is known who may see the row
        IF entity-draft-root IS NOT INITIAL.
          DELETE names WHERE table_line = stream-name.
          APPEND zcl_acap_draft_model=>has_active TO names.
        ENDIF.
      ENDIF.
      DATA(found) = zcl_acap_query=>select_rows( entity = source names = names
                                 where = zcl_acap_query=>combine( first = zcl_acap_query=>combine( first = zcl_acap_query=>where_key( entity = entity keys = resource-keys )
                                                                   second = extra )
                                                  second = filter-where )
                                 filter = filter
                                 order = zcl_acap_query=>order_by( entity = entity orderby = VALUE #( ) ) rows = 1 skip = 0
                                 computed = options-computed ).
      FIELD-SYMBOLS <found> TYPE STANDARD TABLE.
      ASSIGN found->* TO <found>.
      READ TABLE <found> ASSIGNING FIELD-SYMBOL(<one>) INDEX 1.
      IF sy-subrc <> 0.
        RAISE EXCEPTION zcx_axp_http_error=>not_found(
          message = |{ entity-name }{ zcl_acap_query=>key_text( entity = entity keys = resource-keys ) } does not exist| ).
      ENDIF.

      DATA(tag) = COND string( WHEN entity-etag IS NOT INITIAL
                               THEN zcl_acap_json=>etag( fields = entity-fields etag_field = entity-etag data = <one> ) ).
      DATA(changed) = zcl_acap_condition=>changed_of( field = entity-changed_at row = <one> ).
      " If-None-Match of a read answers 304 below, the others 412
      zcl_acap_condition=>check( conditions = VALUE #( if_match            = conditions-if_match
                                                       if_unmodified_since = conditions-if_unmodified_since )
                                 exists = abap_true tag = tag changed = changed ).

      IF resource-property IS NOT INITIAL.
        DATA(field) = COND zif_acap_model=>ty_field( WHEN is_stream = abap_true THEN stream
                                                     ELSE entity-fields[ name = resource-property ] ).
        " raw bytes: a stream, with or without $value, and the $value of a binary property
        IF is_stream = abap_true OR ( resource-raw_value = abap_true AND field-edm = `Edm.Binary` ).
          DATA content TYPE xstring.
          IF is_stream = abap_true AND entity-draft-root IS NOT INITIAL.
            content = draft_content( entity = entity stream = stream keys = resource-keys row = REF #( <one> ) ).
            ASSIGN content TO FIELD-SYMBOL(<bytes>).
          ELSE.
            ASSIGN COMPONENT field-name OF STRUCTURE <one> TO <bytes>.
          ENDIF.
          IF <bytes> IS INITIAL.
            RETURN VALUE #( status = 204 ).
          ENDIF.
          IF conditions-if_none_match IS NOT INITIAL
              AND zcl_acap_condition=>matches_tag( header = conditions-if_none_match tag = tag ) = abap_true.
            RETURN VALUE #( status = 304 etag = tag ).
          ENDIF.
          DATA(media_type) = `application/octet-stream`.
          " a download: an uploaded type must never make a browser render the bytes on this origin
          DATA(disposition) = `attachment`.
          IF is_stream = abap_true.
            ASSIGN COMPONENT field-media_type OF STRUCTURE <one> TO FIELD-SYMBOL(<media_type>).
            " what is stored goes into a header only when it looks like a media type
            IF matches( val = |{ <media_type> }| pcre = `[\w.+-]+/[\w.+-]+(\s*;\s*[\w-]+=[\w.+-]+)*` ).
              media_type = |{ <media_type> }|.
            ENDIF.
            " shown in the browser only on request of the declaration, and only types that cannot hold a script
            IF field-inline = abap_true AND matches( val  = to_lower( media_type )
                                                     pcre = `(image/(png|jpeg|gif|webp|bmp)|application/pdf|text/plain)(\s*;.*)?` ).
              disposition = `inline`.
            ENDIF.
            IF field-file_name IS NOT INITIAL.
              ASSIGN COMPONENT field-file_name OF STRUCTURE <one> TO FIELD-SYMBOL(<file_name>).
              DATA(file_name) = |{ <file_name> }|.
              IF file_name IS NOT INITIAL.
                DATA(plain_name) = replace( val = file_name pcre = `[^A-Za-z0-9._\x20-]` with = `_` occ = 0 ).
                disposition = |{ disposition }; filename="{ plain_name }"|.
                IF plain_name <> file_name.
                  disposition = |{ disposition }; filename*=UTF-8''{ cl_web_http_utility=>escape_url( file_name ) }|.
                ENDIF.
              ENDIF.
            ENDIF.
          ENDIF.
          RETURN VALUE #( status = 200 content_type = media_type data = <bytes> etag = tag disposition = disposition ).
        ENDIF.
        IF field-virtual = abap_true.
          RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                                 code    = `NOT_IMPLEMENTED`
                                                 message = |{ field-prop } is a virtual property: read it with $select={ field-prop }| ).
        ENDIF.
        ASSIGN COMPONENT field-name OF STRUCTURE <one> TO FIELD-SYMBOL(<value>).
        DATA(formatted) = zcl_acap_json=>format( field = field raw = <value> ieee754 = ieee754 ).
        IF formatted-kind = '0' OR zcl_acap_source=>is_missing( field = field row = <one> ) = abap_true.
          RETURN VALUE #( status = 204 ).
        ENDIF.
        IF resource-raw_value = abap_true.
          RETURN VALUE #( status = 200 content_type = `text/plain` body = formatted-text ).
        ENDIF.
        RETURN VALUE #( status       = 200
                        content_type = json_type
                        body         = |\{"@odata.context":"{ prefix }$metadata#{ entity-name }|
                                    && |{ zcl_acap_query=>key_text( entity = entity keys = resource-keys ) }/{ field-prop }",|
                                    && |"value":{ zcl_acap_json=>literal( field = field raw = <value> ieee754 = ieee754 ) }\}| ).
      ENDIF.

      DATA(modified) = zcl_acap_condition=>http_date( changed ).
      " the tag speaks of this row only: fields of other entities, translated and virtual ones and what is
      " expanded can change without it, and then a 304 would keep an old answer alive
      DATA(more_than_row) = xsdbool( options-expand IS NOT INITIAL OR entity-draft-root IS NOT INITIAL ).
      LOOP AT entity-fields INTO DATA(other_field) WHERE of_tree = abap_false
          AND ( path IS NOT INITIAL OR localized = abap_true OR virtual = abap_true ).
        IF options-select IS INITIAL OR line_exists( options-select[ table_line = other_field-name ] ).
          more_than_row = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF conditions-if_none_match IS NOT INITIAL AND more_than_row = abap_false
          AND zcl_acap_condition=>matches_tag( header = conditions-if_none_match tag = tag ) = abap_true.
        RETURN VALUE #( status = 304 etag = tag modified = modified ).
      ENDIF.
      DATA(entity_json) = zcl_acap_json=>row( fields = entity-fields names = options-select data = <one>
                                              ieee754 = ieee754 etag_field = entity-etag ).
      DATA(one_virtual) = virtuals->virtual_fragments( service = service entity = entity names = options-select rows = <found> ieee754 = ieee754 ).
      IF one_virtual[ 1 ] IS NOT INITIAL.
        entity_json = zcl_acap_fragments=>inject( json = entity_json fragment = one_virtual[ 1 ] ).
      ENDIF.
      DATA(one_computed) = zcl_acap_fragments=>computed_fragments( computed = options-computed rows = <found> ieee754 = ieee754 ).
      IF one_computed[ 1 ] IS NOT INITIAL.
        entity_json = zcl_acap_fragments=>inject( json = entity_json fragment = one_computed[ 1 ] ).
      ENDIF.
      IF options-expand IS NOT INITIAL.
        DATA(fragments) = expander->expand_rows( service = service entity = entity expands = options-expand
                                       rows = <found> ieee754 = ieee754 ).
        entity_json = zcl_acap_fragments=>inject( json = entity_json fragment = fragments[ 1 ] ).
      ENDIF.
      RETURN VALUE #( status       = 200
                      content_type = json_type
                      etag         = tag
                      modified     = modified
                      body         = |\{"@odata.context":"{ prefix }$metadata#{ context_head }{ selected }|
                                  && |{ COND string( WHEN entity-singleton = abap_false OR context_head <> entity-name THEN `/$entity` ) }",|
                                  && substring( val = entity_json off = 1 ) ).
    ENDIF.

    " a collection: the client may ask for less than a page, never for more
    DATA(page_cap) = COND i( WHEN entity-max_page_size > 0 THEN entity-max_page_size ELSE max_page_size ).
    DATA(page) = page_cap.
    IF page_size > 0 AND page_size < page.
      page = page_size.
    ENDIF.
    DATA(token) = options-skiptoken.
    DATA(skip) = options-skip + token.
    DATA(take) = page.
    DATA(fetch) = page + 1.
    IF options-has_top = abap_true.
      DATA(limit) = nmax( val1 = options-top - token val2 = 0 ).
      IF limit <= page.
        take = limit.
        fetch = limit.
      ENDIF.
    ENDIF.

    DATA(rows) = zcl_acap_query=>select_rows( entity = source names = zcl_acap_expand=>with_links( entity = entity options = options )
                              where = zcl_acap_query=>combine( first = filter-where second = restriction ) filter = filter
                              order = order rows = fetch skip = skip joins = joined computed = options-computed ).
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    ASSIGN rows->* TO <rows>.
    DATA(more) = xsdbool( lines( <rows> ) > take ).
    IF more = abap_true.
      DELETE <rows> FROM take + 1.
    ENDIF.

    DATA(expanded) = VALUE string_table( ).
    IF options-expand IS NOT INITIAL.
      expanded = expander->expand_rows( service = service entity = entity expands = options-expand rows = <rows> ieee754 = ieee754 ).
    ENDIF.

    DATA(body) = |\{"@odata.context":"{ prefix }$metadata#{ context_head }{ selected }"|.
    IF options-count = abap_true.
      DATA(total) = zcl_acap_query=>count_rows( entity = source filter = filter extra = restriction ).
      body = body && COND string( WHEN ieee754 = abap_true THEN |,"@odata.count":"{ total }"| ELSE |,"@odata.count":{ total }| ).
    ENDIF.
    body = body && `,"value":[`.
    DATA(virtual_json) = virtuals->virtual_fragments( service = service entity = entity names = options-select rows = <rows> ieee754 = ieee754 ).
    DATA(computed_json) = zcl_acap_fragments=>computed_fragments( computed = options-computed rows = <rows> ieee754 = ieee754 ).
    LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<row>).
      DATA(row_index) = sy-tabix.
      IF row_index > 1.
        body = body && `,`.
      ENDIF.
      DATA(row_json) = zcl_acap_json=>row( fields = entity-fields names = options-select data = <row>
                                           ieee754 = ieee754 etag_field = entity-etag ).
      IF virtual_json[ row_index ] IS NOT INITIAL.
        row_json = zcl_acap_fragments=>inject( json = row_json fragment = virtual_json[ row_index ] ).
      ENDIF.
      IF computed_json[ row_index ] IS NOT INITIAL.
        row_json = zcl_acap_fragments=>inject( json = row_json fragment = computed_json[ row_index ] ).
      ENDIF.
      IF options-expand IS NOT INITIAL.
        row_json = zcl_acap_fragments=>inject( json = row_json fragment = expanded[ row_index ] ).
      ENDIF.
      body = body && row_json.
    ENDLOOP.
    body = body && `]`.
    IF more = abap_true.
      DATA(link) = |{ link_name }?{ options-link_base }{ COND string( WHEN options-link_base IS NOT INITIAL THEN `&` ) }$skiptoken={ token + take }|.
      body = body && |,"@odata.nextLink":"{ escape( val = link format = cl_abap_format=>e_json_string ) }"|.
    ENDIF.
    body = body && `}`.

    result = VALUE #( status = 200 content_type = json_type body = body ).
    IF page_size > 0 AND page_size <= page_cap.
      result-applied = |odata.maxpagesize={ page_size }|.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
