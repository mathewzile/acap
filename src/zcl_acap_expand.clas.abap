"! $expand: reads the children of all rows of a level together and writes them as JSON
CLASS zcl_acap_expand DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! max_expand_total: most rows all $expand of one read may fetch together
    METHODS constructor
      IMPORTING access           TYPE REF TO zcl_acap_access
                handlers         TYPE zif_acap_handler=>ty_registrations
                request          TYPE REF TO zif_axp_request
                max_expand_total TYPE i.

    "! One JSON fragment per row, ,"Items":[...], for the expanded compositions: one SELECT per composition
    METHODS expand_rows
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                expands       TYPE zif_acap_url=>ty_expands
                rows          TYPE STANDARD TABLE
                ieee754       TYPE abap_bool
                levels        TYPE i DEFAULT 1
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_axp_http_error.

    CLASS-METHODS nav_of
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                name          TYPE string
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_composition.

    CLASS-METHODS nested_options
      IMPORTING expand        TYPE zif_acap_url=>ty_expand
                child         TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_options
      RAISING   zcx_axp_http_error.

    "! The fields to select: the chosen ones plus what $expand joins on
    CLASS-METHODS with_links
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                options       TYPE zif_acap_url=>ty_options
      RETURNING VALUE(result) TYPE string_table.

  PRIVATE SECTION.
    CONSTANTS max_expand_rows TYPE i VALUE 20000.

    CONSTANTS max_expand_levels TYPE i VALUE 5.

    TYPES:
      "! The number of children for one combination of link values
      BEGIN OF ty_total,
        key TYPE string,
        n   TYPE i,
      END OF ty_total,
      ty_totals TYPE HASHED TABLE OF ty_total WITH UNIQUE KEY key.

    "! Takes $levels out of the options of an expand. rest: the other options; levels: empty, max or a number
    CLASS-METHODS split_levels
      IMPORTING options TYPE string
      EXPORTING rest    TYPE string
                levels  TYPE string
      RAISING   zcx_axp_http_error.

    "! Items($apply=...): the transformations run once for each parent, all in one statement for a block of parents.
    "! Adds the result to the fragment of each row
    METHODS apply_children
      IMPORTING service    TYPE zif_acap_model=>ty_service
                child      TYPE zif_acap_model=>ty_entity
                name       TYPE string
                links      TYPE zif_acap_model=>ty_links
                nested     TYPE zif_acap_url=>ty_options
                conditions TYPE string_table
                rows       TYPE STANDARD TABLE
                ieee754    TYPE abap_bool
      CHANGING  fragments  TYPE string_table
      RAISING   zcx_axp_http_error.

    "! The number of children of each parent, counted by the database
    METHODS child_totals
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                composition   TYPE zif_acap_model=>ty_composition
                conditions    TYPE string_table
                filter        TYPE zcl_acap_filter=>ty_filter
      RETURNING VALUE(result) TYPE ty_totals
      RAISING   zcx_axp_http_error.

    DATA access TYPE REF TO zcl_acap_access.
    DATA virtuals TYPE REF TO zcl_acap_fragments.
    DATA max_expand_total TYPE i.
    "! rows the $expand of this read have fetched so far
    DATA expanded TYPE i.
ENDCLASS.



CLASS zcl_acap_expand IMPLEMENTATION.

  METHOD constructor.
    me->access = access.
    me->max_expand_total = max_expand_total.
    virtuals = NEW #( access = access handlers = handlers request = request ).
  ENDMETHOD.


  METHOD split_levels.
    CLEAR: rest, levels.
    LOOP AT zcl_acap_url=>split_top( text = options separator = `;` ) INTO DATA(part).
      part = condense( part ).
      IF part CP `$levels=*`.
        levels = substring_after( val = part sub = `=` ).
        IF NOT matches( val = levels pcre = `max|[1-9][0-9]{0,2}` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$levels must be a number from 1, or max` ).
        ENDIF.
      ELSEIF part IS NOT INITIAL.
        rest = rest && COND string( WHEN rest IS NOT INITIAL THEN `;` ) && part.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD expand_rows.
    DO lines( rows ) TIMES.
      APPEND `` TO result.
    ENDDO.
    IF rows IS INITIAL.
      RETURN.
    ENDIF.
    IF levels > max_expand_levels.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                              code    = `NOT_IMPLEMENTED`
                                              message = |$expand goes { max_expand_levels } levels deep at most| ).
    ENDIF.
    LOOP AT expands INTO DATA(expand).
      DATA(composition) = nav_of( entity = entity name = expand-name ).
      DATA(to_one) = xsdbool( line_exists( entity-associations[ name = expand-name ] ) ).
      DATA(child) = service-entities[ name = composition-target ].
      access->check( entity = child activity = zcl_acap_access=>activity-read ).
      " $levels: the same expand again inside itself, which needs a navigation to the same entity (a tree)
      split_levels( EXPORTING options = expand-options IMPORTING rest = DATA(other_options) levels = DATA(wanted_levels) ).
      DATA(nested) = nested_options( expand = expand child = child service = service ).
      IF wanted_levels IS NOT INITIAL.
        IF child-name <> entity-name.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |$levels: { expand-name } must lead back to { entity-name }| ).
        ENDIF.
        IF line_exists( nested-expand[ name = expand-name ] ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |$levels and a nested $expand of { expand-name } say the same thing twice| ).
        ENDIF.
        " max is as deep as is still possible from here
        DATA(depth) = COND i( WHEN wanted_levels = `max` THEN max_expand_levels - levels + 1 ELSE wanted_levels ).
        IF depth > max_expand_levels - levels + 1.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |$levels: $expand goes { max_expand_levels } levels deep at most| ).
        ENDIF.
        IF depth > 1.
          APPEND VALUE #( name = expand-name kind = expand-kind
                          options = |{ other_options };$levels={ depth - 1 }| ) TO nested-expand.
        ENDIF.
      ENDIF.

      " the children of all parents of the page, in blocks of parents: one statement for up to a block
      DATA(in_lists) = zcl_acap_query=>link_conditions( entity = entity composition = composition rows = rows ).

      IF nested-apply IS NOT INITIAL.
        IF to_one = abap_true OR expand-kind IS NOT INITIAL OR wanted_levels IS NOT INITIAL.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$expand { expand-name }: $apply belongs to a collection| ).
        ENDIF.
        apply_children( EXPORTING service = service child = child name = expand-name links = composition-links nested = nested
                                  conditions = in_lists rows = rows ieee754 = ieee754
                        CHANGING  fragments = result ).
        CONTINUE.
      ENDIF.

      " what is read: the entity, with a column for each path and count that the expressions name
      DATA(source) = COND #( WHEN nested-entity IS INITIAL THEN child ELSE nested-entity ).
      access->check_targets( service = service targets = nested-targets ).
      DATA(filter) = VALUE zcl_acap_filter=>ty_filter( ).
      IF nested-filter IS NOT INITIAL.
        filter = zcl_acap_reach=>filter( EXPORTING text = nested-filter service = service computed = nested-computed
                                         CHANGING  entity = source ).
      ENDIF.
      filter = access->restrict( entity = child service = service base = filter ).
      IF nested-search IS NOT INITIAL.
        filter = zcl_acap_search=>add( entity = child service = service search = nested-search filter = filter ).
      ENDIF.
      access->check_order( service = service entity = child orderby = nested-orderby ).

      " $skip and $top count per parent, in the database; then only it knows how many children there are
      DATA(trimmed) = xsdbool( nested-skip > 0 OR nested-has_top = abap_true ).
      DATA(totals) = COND ty_totals( WHEN expand-kind = 'C' OR ( trimmed = abap_true AND nested-count = abap_true )
        THEN child_totals( entity = source composition = composition conditions = in_lists filter = filter ) ).

      " Tasks/$count: no child row is read
      IF expand-kind = 'C'.
        LOOP AT rows ASSIGNING FIELD-SYMBOL(<counted_parent>).
          DATA(counted_index) = sy-tabix.
          DATA(parent_total_key) = ``.
          LOOP AT composition-links INTO DATA(link).
            ASSIGN COMPONENT link-parent_field OF STRUCTURE <counted_parent> TO FIELD-SYMBOL(<parent_value>).
            DATA(parent_text) = |{ <parent_value> }|.
            parent_total_key = parent_total_key && |{ strlen( parent_text ) }:{ parent_text };|.
          ENDLOOP.
          result[ counted_index ] = result[ counted_index ]
            && |,"{ expand-name }@odata.count":{ VALUE #( totals[ key = parent_total_key ]-n OPTIONAL ) }|.
        ENDLOOP.
        CONTINUE.
      ENDIF.
      DATA(names) = with_links( entity = child options = nested ).
      IF names IS NOT INITIAL.
        LOOP AT composition-links INTO link.
          IF NOT line_exists( names[ table_line = link-child_field ] ).
            APPEND link-child_field TO names.
          ENDIF.
        ENDLOOP.
      ENDIF.
      " the children of one parent all come from one block, so the order within a parent is the database's
      DATA found TYPE REF TO data.
      CLEAR found.
      FIELD-SYMBOLS <found> TYPE STANDARD TABLE.
      FIELD-SYMBOLS <more> TYPE STANDARD TABLE.
      LOOP AT in_lists INTO DATA(in_list).
        DATA(part) = zcl_acap_query=>select_rows( entity = source
                                  names  = names
                                  where  = zcl_acap_query=>combine( first = in_list second = filter-where )
                                  filter = filter
                                  order  = zcl_acap_query=>order_by( entity = source orderby = nested-orderby service = service )
                                  rows   = COND #( WHEN found IS BOUND THEN max_expand_rows + 1 - lines( <found> )
                                                   ELSE max_expand_rows + 1 )
                                  skip   = 0
                                  joins  = zcl_acap_query=>joins( entity = source orderby = nested-orderby service = service )
                                  computed = nested-computed
                                  per = COND #( WHEN trimmed = abap_true
                                                THEN VALUE #( FOR l IN composition-links ( l-child_field ) ) )
                                  per_skip = nested-skip
                                  per_top = nested-top
                                  per_has_top = nested-has_top ).
        IF found IS NOT BOUND.
          found = part.
          ASSIGN found->* TO <found>.
        ELSE.
          ASSIGN part->* TO <more>.
          APPEND LINES OF <more> TO <found>.
        ENDIF.
        IF lines( <found> ) > max_expand_rows.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |$expand of { expand-name } returns more than { max_expand_rows } rows; take fewer rows or add a $filter| ).
        ENDIF.
      ENDLOOP.
      expanded = expanded + lines( <found> ).
      IF expanded > max_expand_total.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |$expand returns more than { max_expand_total } rows in all; take fewer rows or add a $filter| ).
      ENDIF.

      " the child rows by the values of their link fields, in the order they were read
      TYPES: BEGIN OF ty_group,
               key     TYPE string,
               indices TYPE STANDARD TABLE OF i WITH EMPTY KEY,
               items   TYPE string_table,
             END OF ty_group.
      DATA groups TYPE HASHED TABLE OF ty_group WITH UNIQUE KEY key.
      CLEAR groups.
      LOOP AT <found> ASSIGNING FIELD-SYMBOL(<child>).
        DATA(found_index) = sy-tabix.
        DATA(child_key) = ``.
        LOOP AT composition-links INTO link.
          ASSIGN COMPONENT link-child_field OF STRUCTURE <child> TO FIELD-SYMBOL(<link_value>).
          DATA(text) = |{ <link_value> }|.
          child_key = child_key && |{ strlen( text ) }:{ text };|.
        ENDLOOP.
        ASSIGN groups[ key = child_key ] TO FIELD-SYMBOL(<group>).
        IF sy-subrc <> 0.
          INSERT VALUE #( key = child_key ) INTO TABLE groups ASSIGNING <group>.
        ENDIF.
        APPEND found_index TO <group>-indices.
      ENDLOOP.

      " Tasks/$count and Tasks/$ref show no properties: no handlers and no deeper expand are run for them
      DATA(deeper) = VALUE string_table( ).
      IF nested-expand IS NOT INITIAL AND expand-kind IS INITIAL.
        deeper = expand_rows( service = service entity = child expands = nested-expand
                              rows = <found> ieee754 = ieee754 levels = levels + 1 ).
      ENDIF.
      DATA(virtual_json) = COND string_table( WHEN expand-kind IS INITIAL
        THEN virtuals->virtual_fragments( service = service entity = child names = nested-select rows = <found> ieee754 = ieee754 ) ).
      DATA(computed_json) = zcl_acap_fragments=>computed_fragments( computed = nested-computed rows = <found> ieee754 = ieee754 ).
      DATA(id_writer) = COND #( WHEN expand-kind = 'R' THEN NEW zcl_acap_write( service = service handlers = VALUE #( ) request = VALUE #( ) ) ).
      LOOP AT groups ASSIGNING <group>.
        IF expand-kind = 'C'.
          EXIT.
        ENDIF.
        LOOP AT <group>-indices INTO DATA(at).
          ASSIGN <found>[ at ] TO FIELD-SYMBOL(<line>).
          IF expand-kind = 'R'.
            " the id of the child, as the client would write it in a URL
            DATA(line_ref) = REF data( <line> ).
            DATA(id) = child-name && zcl_acap_query=>key_text( entity = child keys = id_writer->keys_of( entity = child row = line_ref ) ).
            APPEND |\{"@odata.id":"{ escape( val = id format = cl_abap_format=>e_json_string ) }"\}| TO <group>-items.
            CONTINUE.
          ENDIF.
          DATA(json) = zcl_acap_json=>row( fields = child-fields names = nested-select data = <line>
                                           ieee754 = ieee754 etag_field = child-etag ).
          IF virtual_json[ at ] IS NOT INITIAL.
            json = zcl_acap_fragments=>inject( json = json fragment = virtual_json[ at ] ).
          ENDIF.
          IF computed_json[ at ] IS NOT INITIAL.
            json = zcl_acap_fragments=>inject( json = json fragment = computed_json[ at ] ).
          ENDIF.
          IF deeper IS NOT INITIAL.
            json = zcl_acap_fragments=>inject( json = json fragment = deeper[ at ] ).
          ENDIF.
          APPEND json TO <group>-items.
        ENDLOOP.
      ENDLOOP.

      LOOP AT rows ASSIGNING FIELD-SYMBOL(<parent>).
        DATA(parent_index) = sy-tabix.
        DATA(parent_key) = ``.
        LOOP AT composition-links INTO link.
          ASSIGN COMPONENT link-parent_field OF STRUCTURE <parent> TO FIELD-SYMBOL(<value>).
          text = |{ <value> }|.
          parent_key = parent_key && |{ strlen( text ) }:{ text };|.
        ENDLOOP.
        DATA(items_text) = ``.
        DATA(one_text) = `null`.
        DATA(total) = 0.
        IF trimmed = abap_true AND nested-count = abap_true.
          total = VALUE #( totals[ key = parent_key ]-n OPTIONAL ).
        ENDIF.
        ASSIGN groups[ key = parent_key ] TO <group>.
        IF sy-subrc = 0.
          items_text = concat_lines_of( table = <group>-items sep = `,` ).
          IF trimmed = abap_false.
            total = lines( <group>-indices ).
          ENDIF.
          IF lines( <group>-items ) > 0.
            one_text = <group>-items[ 1 ].
          ENDIF.
        ENDIF.
        IF expand-kind = 'C'.
          result[ parent_index ] = result[ parent_index ] && |,"{ expand-name }@odata.count":{ total }|.
        ELSEIF to_one = abap_true.
          " an association is one entity or null
          result[ parent_index ] = result[ parent_index ] && |,"{ expand-name }":{ one_text }|.
        ELSE.
          result[ parent_index ] = result[ parent_index ]
            && COND string( WHEN nested-count = abap_true THEN |,"{ expand-name }@odata.count":{ total }| )
            && |,"{ expand-name }":[{ items_text }]|.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD apply_children.
    IF nested-expand IS NOT INITIAL OR contains( val = nested-apply pcre = `\b(ancestors|descendants|traverse|expand|TopLevels)\s*\(` ).
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                              code    = `NOT_IMPLEMENTED`
                                              message = |$expand { name }: trees and a further $expand are not possible with $apply| ).
    ENDIF.
    TYPES: BEGIN OF ty_items,
             key   TYPE string,
             items TYPE string_table,
           END OF ty_items.
    DATA groups TYPE HASHED TABLE OF ty_items WITH UNIQUE KEY key.
    DATA wanted TYPE string_table.
    IF condense( nested-apply_select ) <> `*`.
      LOOP AT zcl_acap_url=>split_top( text = nested-apply_select separator = `,` ) INTO DATA(selected) WHERE table_line IS NOT INITIAL.
        APPEND condense( selected ) TO wanted.
      ENDLOOP.
    ENDIF.
    ASSIGN rows[ 1 ] TO FIELD-SYMBOL(<any_parent>).

    LOOP AT conditions INTO DATA(condition).
      DATA(applied) = NEW zcl_acap_apply( service = service entity = child access = access )->run( VALUE #(
        apply   = nested-apply
        extra   = condition
        compute = nested-apply_compute
        filter  = nested-filter
        search  = nested-search
        orderby = nested-apply_orderby
        per     = VALUE #( FOR one IN links ( one-child_field ) )
        take    = max_expand_rows + 1 ) ).
      expanded = expanded + lines( applied-rows ).
      IF lines( applied-rows ) > max_expand_rows OR expanded > max_expand_total.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |$expand of { name } returns too many rows; take fewer rows or aggregate further| ).
      ENDIF.
      LOOP AT applied-shapes ASSIGNING FIELD-SYMBOL(<shape>).
        LOOP AT <shape> INTO DATA(column).
          " the link to the parent belongs to an aggregated row only when the request groups by it
          IF applied-aggregated = abap_true AND line_exists( applied-per[ table_line = column-slot ] )
              AND NOT contains( val = nested-apply pcre = |groupby\\s*\\(\\s*\\([^)]*\\b{ replace( val = column-name sub = `$` with = `\$` ) }\\b| ).
            DELETE <shape>.
          ELSEIF wanted IS NOT INITIAL AND NOT line_exists( wanted[ table_line = column-name ] )
              AND NOT line_exists( wanted[ table_line = substring_before( val = column-name && `/` sub = `/` ) ] ).
            DELETE <shape>.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
      LOOP AT applied-rows INTO DATA(row).
        DATA(key) = ``.
        LOOP AT links INTO DATA(link).
          " the text of the value as the parent has it
          ASSIGN COMPONENT link-parent_field OF STRUCTURE <any_parent> TO FIELD-SYMBOL(<parent_field>).
          ASSIGN COMPONENT applied-per[ sy-tabix ] OF STRUCTURE row TO FIELD-SYMBOL(<slot>).
          DATA typed TYPE REF TO data.
          CREATE DATA typed LIKE <parent_field>.
          typed->* = <slot>.
          DATA(text) = |{ typed->* }|.
          key = key && |{ strlen( text ) }:{ text };|.
        ENDLOOP.
        ASSIGN groups[ key = key ] TO FIELD-SYMBOL(<group>).
        IF sy-subrc <> 0.
          INSERT VALUE #( key = key ) INTO TABLE groups ASSIGNING <group>.
        ENDIF.
        APPEND zcl_acap_read=>apply_json( columns = applied-shapes[ row-xset ] row = row prefix = `` ieee754 = ieee754 ) TO <group>-items.
      ENDLOOP.
    ENDLOOP.

    LOOP AT rows ASSIGNING FIELD-SYMBOL(<parent>).
      DATA(index) = sy-tabix.
      key = ``.
      LOOP AT links INTO link.
        ASSIGN COMPONENT link-parent_field OF STRUCTURE <parent> TO <parent_field>.
        text = |{ <parent_field> }|.
        key = key && |{ strlen( text ) }:{ text };|.
      ENDLOOP.
      DATA(items) = VALUE string_table( groups[ key = key ]-items OPTIONAL ).
      IF nested-count = abap_true.
        fragments[ index ] = fragments[ index ] && |,"{ name }@odata.count":{ lines( items ) }|.
      ENDIF.
      IF nested-skip > 0.
        DELETE items TO nested-skip.
      ENDIF.
      IF nested-has_top = abap_true.
        DELETE items FROM nested-top + 1.
      ENDIF.
      fragments[ index ] = fragments[ index ] && |,"{ name }":[{ concat_lines_of( table = items sep = `,` ) }]|.
    ENDLOOP.
  ENDMETHOD.


  METHOD nav_of.
    IF line_exists( entity-associations[ name = name ] ).
      result = entity-associations[ name = name ].
    ELSE.
      result = entity-collections[ name = name ].
    ENDIF.
  ENDMETHOD.


  METHOD nested_options.
    DATA(query) = ``.
    " $levels is not a query option of the children: expand_rows handles it
    split_levels( EXPORTING options = expand-options IMPORTING rest = DATA(rest) ).
    LOOP AT zcl_acap_url=>split_top( text = rest separator = `;` ) INTO DATA(part).
      part = condense( part ).
      IF part IS INITIAL.
        CONTINUE.
      ENDIF.
      DATA(eq) = find( val = part sub = `=` ).
      IF eq < 0.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$expand option { part } has no value| ).
      ENDIF.
      DATA(value) = substring( val = part off = eq + 1 ).
      value = replace( val = value sub = `%` with = `%25` occ = 0 ).
      value = replace( val = value sub = `&` with = `%26` occ = 0 ).
      value = replace( val = value sub = `+` with = `%2B` occ = 0 ).
      query = query && COND string( WHEN query IS NOT INITIAL THEN `&` ) && substring( val = part len = eq ) && `=` && value.
    ENDLOOP.
    result = zcl_acap_url=>parse_query( query_string = query entity = child service = service nested = abap_true ).
  ENDMETHOD.


  METHOD with_links.
    result = options-select.
    IF result IS INITIAL.
      RETURN.
    ENDIF.
    LOOP AT options-expand INTO DATA(expand).
      DATA(nav) = nav_of( entity = entity name = expand-name ).
      LOOP AT nav-links INTO DATA(link).
        IF NOT line_exists( result[ table_line = link-parent_field ] ).
          APPEND link-parent_field TO result.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD child_totals.
    DATA(count_fields) = VALUE string_table( FOR l IN composition-links ( l-child_field ) ).
    FIELD-SYMBOLS <grouped> TYPE STANDARD TABLE.
    LOOP AT conditions INTO DATA(in_list).
      DATA(grouped) = zcl_acap_query=>select_rows( entity   = entity
                                   names    = VALUE #( )
                                   where    = zcl_acap_query=>combine( first = in_list second = filter-where )
                                   filter   = filter
                                   order    = concat_lines_of( table = count_fields sep = `, ` )
                                   rows     = max_expand_rows + 1
                                   skip     = 0
                                   count_by = count_fields ).
      ASSIGN grouped->* TO <grouped>.
      LOOP AT <grouped> ASSIGNING FIELD-SYMBOL(<group_row>).
        DATA(total_key) = ``.
        LOOP AT composition-links INTO DATA(link).
          ASSIGN COMPONENT link-child_field OF STRUCTURE <group_row> TO FIELD-SYMBOL(<group_value>).
          DATA(group_text) = |{ <group_value> }|.
          total_key = total_key && |{ strlen( group_text ) }:{ group_text };|.
        ENDLOOP.
        ASSIGN COMPONENT `CNT` OF STRUCTURE <group_row> TO FIELD-SYMBOL(<group_count>).
        INSERT VALUE #( key = total_key n = <group_count> ) INTO TABLE result.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
