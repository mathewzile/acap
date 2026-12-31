CLASS zcl_acap_url DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! Parameter aliases: Total(items=@i)?@i=[...] and $filter=name eq @n&@n='x' become the same URL without them.
    "! Both parts are still encoded
    CLASS-METHODS resolve_aliases
      CHANGING path  TYPE string
               query TYPE string.

    "! The resource a path asks for: entity set, one entity, one property, $count.
    "! path is the part below the service root, still percent-encoded
    CLASS-METHODS parse_path
      IMPORTING path          TYPE string
                service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_resource
      RAISING   zcx_axp_http_error.

    "! The system query options of a query string (without the question mark)
    "! nested: the options inside $expand(...).
    "! odata_401 (answered version 4.01 or higher): system options without $ and in any case, such as top=1 or $TOP=1.
    "! service: needed for expressions with paths and counts
    CLASS-METHODS parse_query
      IMPORTING query_string  TYPE string
                entity        TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service OPTIONAL
                nested        TYPE abap_bool DEFAULT abap_false
                odata_401     TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_options
      RAISING   zcx_axp_http_error.

    "! Splits at a separator that is outside quotes (single or double) and brackets of any kind
    CLASS-METHODS split_top
      IMPORTING text          TYPE string
                separator     TYPE string
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    "! Makes each expression of an $orderby a $compute item named zorder_n, and each collection/$count a property of the
    "! entity; returns the $orderby with these names
    CLASS-METHODS sort_expressions
      IMPORTING orderby       TYPE string
                service       TYPE zif_acap_model=>ty_service
      CHANGING  expressions   TYPE string_table
                entity        TYPE zif_acap_model=>ty_entity
                targets       TYPE string_table
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! Puts the values of the aliases into a part of the URL, but not into quoted text. pattern: what has to stand before
    CLASS-METHODS put_aliases
      IMPORTING aliases TYPE zif_acap_model=>ty_params
                pattern TYPE string
      CHANGING  text    TYPE string.
    CLASS-METHODS parse_expand
      IMPORTING value         TYPE string
                entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_expands
      RAISING   zcx_axp_http_error.
    CLASS-METHODS decode
      IMPORTING value         TYPE string
                plus          TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS parse_keys
      IMPORTING predicate     TYPE string
                entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_keys
      RAISING   zcx_axp_http_error.
    CLASS-METHODS split_items
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_axp_http_error.
    CLASS-METHODS number
      IMPORTING name          TYPE string
                value         TYPE string
      RETURNING VALUE(result) TYPE i
      RAISING   zcx_axp_http_error.
    CLASS-METHODS parse_select
      IMPORTING value         TYPE string
                entity        TYPE zif_acap_model=>ty_entity
                computed      TYPE zif_acap_url=>ty_computeds OPTIONAL
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_axp_http_error.
    CLASS-METHODS parse_orderby
      IMPORTING value         TYPE string
                entity        TYPE zif_acap_model=>ty_entity
                computed      TYPE zif_acap_url=>ty_computeds OPTIONAL
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_orders
      RAISING   zcx_axp_http_error.
    CLASS-METHODS not_implemented
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_url IMPLEMENTATION.

  METHOD decode.
    result = value.
    IF plus = abap_true.
      result = replace( val = result sub = `+` with = ` ` occ = 0 ).
    ENDIF.
    IF find( val = result sub = `%` ) >= 0.
      result = cl_web_http_utility=>unescape_url( result ).
    ENDIF.
  ENDMETHOD.


  METHOD resolve_aliases.
    IF NOT contains( val = query pcre = `(^|&)(@|%40)[A-Za-z_]` ).
      RETURN.
    ENDIF.
    SPLIT query AT `&` INTO TABLE DATA(pairs).
    DATA aliases TYPE STANDARD TABLE OF zif_acap_model=>ty_param WITH EMPTY KEY.
    LOOP AT pairs INTO DATA(pair).
      FIND PCRE `^(?:@|%40)([A-Za-z_]\w*)=(.*)$` IN pair SUBMATCHES DATA(name) DATA(value).
      IF sy-subrc = 0.
        " type: the value, still encoded; a plus is a space in a query, but not in the path
        APPEND VALUE #( name = name type = replace( val = value sub = `+` with = `%20` occ = 0 ) ) TO aliases.
        DELETE pairs.
      ENDIF.
    ENDLOOP.
    LOOP AT pairs ASSIGNING FIELD-SYMBOL(<pair>).
      IF NOT matches( val = <pair> pcre = `(?i)(\$|%24)?search=.*` ).
        put_aliases( EXPORTING aliases = aliases pattern = `` CHANGING text = <pair> ).
      ENDIF.
    ENDLOOP.
    query = concat_lines_of( table = pairs sep = `&` ).
    " in the path only as the value of a key or an argument: Orders(orderId=@id)
    put_aliases( EXPORTING aliases = aliases pattern = `(?<=[(=,]|%28|%3D|%2C)` CHANGING text = path ).
  ENDMETHOD.


  METHOD put_aliases.
    DATA(search) = `(?i)(?:'|%27)(?:(?!'|%27).)*(?:'|%27)|` && pattern && `(?:@|%40)([a-z_]\w*)`.
    FIND ALL OCCURRENCES OF PCRE search IN text RESULTS DATA(found).
    DATA(done) = ``.
    DATA(from) = 0.
    LOOP AT found INTO DATA(hit).
      DATA(size) = VALUE i( hit-submatches[ 1 ]-length OPTIONAL ).
      IF size <= 0.
        CONTINUE.
      ENDIF.
      DATA(name) = substring( val = text off = hit-submatches[ 1 ]-offset len = size ).
      READ TABLE aliases INTO DATA(alias) WITH KEY name = name.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      done = done && substring( val = text off = from len = hit-offset - from ) && alias-type.
      from = hit-offset + hit-length.
    ENDLOOP.
    text = done && substring( val = text off = from ).
  ENDMETHOD.


  METHOD not_implemented.
    result = NEW #( status = 501 code = `NOT_IMPLEMENTED` message = message ).
  ENDMETHOD.


  METHOD split_items.
    DATA(quoted) = abap_false.
    DATA(current) = ``.
    DO strlen( text ) TIMES.
      DATA(ch) = substring( val = text off = sy-index - 1 len = 1 ).
      IF ch = `'`.
        quoted = xsdbool( quoted = abap_false ).
      ENDIF.
      IF ch = `,` AND quoted = abap_false.
        APPEND current TO result.
        CLEAR current.
      ELSE.
        current = current && ch.
      ENDIF.
    ENDDO.
    IF quoted = abap_true.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |A quote in { text } is not closed| ).
    ENDIF.
    APPEND current TO result.
  ENDMETHOD.


  METHOD split_top.
    " the quote that is open: ' of a text value, or a double one of a search phrase or of JSON
    DATA(quote) = ``.
    DATA(escaped) = abap_false.
    DATA(depth) = 0.
    DATA(current) = ``.
    DO strlen( text ) TIMES.
      DATA(ch) = substring( val = text off = sy-index - 1 len = 1 ).
      DATA(quoted) = xsdbool( quote IS NOT INITIAL ).
      IF quoted = abap_true.
        IF escaped = abap_true.
          escaped = abap_false.
        ELSEIF quote = `"` AND ch = `\`.
          escaped = abap_true.
        ELSEIF ch = quote.
          CLEAR quote.
        ENDIF.
      ELSEIF ch = `'` OR ch = `"`.
        quote = ch.
      ELSE.
        IF ch = `(` OR ch = `[` OR ch = `{`.
          depth = depth + 1.
        ELSEIF ch = `)` OR ch = `]` OR ch = `}`.
          depth = depth - 1.
          IF depth < 0.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |A closing parenthesis in { text } has no opening one| ).
          ENDIF.
        ENDIF.
      ENDIF.
      IF ch = separator AND quoted = abap_false AND depth = 0.
        APPEND current TO result.
        CLEAR current.
      ELSE.
        current = current && ch.
      ENDIF.
    ENDDO.
    IF quote IS NOT INITIAL OR depth <> 0.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |A quote or parenthesis in { text } is not closed| ).
    ENDIF.
    APPEND current TO result.
  ENDMETHOD.


  METHOD parse_expand.
    DATA(star) = abap_false.
    LOOP AT split_top( text = value separator = `,` ) INTO DATA(item).
      item = condense( item ).
      IF item IS INITIAL.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$expand is empty or has an empty item` ).
      ENDIF.
      IF item = `*`.
        " every navigation property but those of drafts; an entity without any has nothing to expand, which is no error
        star = abap_true.
        LOOP AT VALUE zif_acap_model=>ty_compositions( ( LINES OF entity-collections ) ( LINES OF entity-associations ) ) INTO DATA(all)
            WHERE of_draft = abap_false.
          IF NOT line_exists( result[ name = all-name ] ).
            APPEND VALUE #( name = all-name ) TO result.
          ENDIF.
        ENDLOOP.
        CONTINUE.
      ENDIF.
      DATA(open) = find( val = item sub = `(` ).
      DATA(name) = condense( COND string( WHEN open >= 0 THEN substring( val = item len = open ) ELSE item ) ).
      DATA(options) = ``.
      IF open >= 0.
        IF substring( val = item off = strlen( item ) - 1 len = 1 ) <> `)`.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$expand item { item } is not closed| ).
        ENDIF.
        options = substring( val = item off = open + 1 len = strlen( item ) - open - 2 ).
      ENDIF.
      " Tasks/$count and Tasks/$ref (or Project/$ref) are the only paths: a path may go through complex
      " properties only, and the entities of a service have none
      DATA(kind) = ''.
      IF name IS NOT INITIAL AND find( val = name sub = `/` ) > 0.
        SPLIT name AT `/` INTO TABLE DATA(steps).
        IF lines( steps ) = 2 AND ( steps[ 2 ] = `$count` OR steps[ 2 ] = `$ref` ).
          kind = COND #( WHEN steps[ 2 ] = `$count` THEN 'C' ELSE 'R' ).
          name = condense( steps[ 1 ] ).
          IF kind = 'C' AND NOT line_exists( entity-collections[ name = name ] ).
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$expand { name }/$count: { name } is not a collection of { entity-name }| ).
          ENDIF.
        ELSE.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |$expand { name }: a path may only go through complex properties, and { entity-name } has none; | &&
                      |write nested options, such as Items($expand=Notes), or end the path in $count or $ref| ).
        ENDIF.
      ENDIF.
      IF name IS INITIAL OR NOT matches( val = name pcre = `[A-Za-z][A-Za-z0-9_]*` ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$expand { name } is not a navigation property| ).
      ENDIF.
      IF NOT line_exists( entity-collections[ name = name ] ) AND NOT line_exists( entity-associations[ name = name ] ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ entity-name } has no navigation property { name }| ).
      ENDIF.
      IF line_exists( result[ name = name ] ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$expand names { name } twice| ).
      ENDIF.
      APPEND VALUE #( name = name options = options kind = kind ) TO result.
    ENDLOOP.
    IF result IS INITIAL AND star = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$expand is empty` ).
    ENDIF.
  ENDMETHOD.


  METHOD parse_keys.
    IF predicate IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |The key of { entity-name } is empty| ).
    ENDIF.
    DATA(items) = split_items( predicate ).
    " IsActiveEntity may be left out: true
    DATA(entity_keys) = entity-keys.
    IF entity-draft-root IS NOT INITIAL.
      DELETE entity_keys WHERE table_line = zcl_acap_draft_model=>flag.
    ENDIF.
    LOOP AT items INTO DATA(item).
      DATA(text) = condense( item ).
      DATA(name) = ``.
      DATA(value) = text.
      " binary'AQ==' may contain =, which is no name separator
      IF text IS NOT INITIAL AND substring( val = text len = 1 ) <> `'` AND NOT matches( val = text pcre = `binary'.*` ).
        DATA(eq) = find( val = text sub = `=` ).
        IF eq >= 0.
          name = condense( substring( val = text len = eq ) ).
          value = condense( substring( val = text off = eq + 1 ) ).
        ENDIF.
      ENDIF.
      IF value IS INITIAL.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |A key value of { entity-name } is empty| ).
      ENDIF.

      DATA(key) = VALUE zif_acap_url=>ty_key( ).
      IF substring( val = value len = 1 ) = `'`.
        IF strlen( value ) < 2 OR substring( val = value off = strlen( value ) - 1 len = 1 ) <> `'`.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |A quote in { value } is not closed| ).
        ENDIF.
        key-literal = replace( val = substring( val = value off = 1 len = strlen( value ) - 2 )
                               sub = `''` with = `'` occ = 0 ).
        key-is_string = abap_true.
      ELSE.
        key-literal = value.
      ENDIF.

      IF name IS INITIAL.
        IF lines( entity_keys ) <> 1 OR lines( items ) <> 1.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |{ entity-name } has { lines( entity-keys ) } key fields; write each as name=value| ).
        ENDIF.
        key-field = entity_keys[ 1 ].
      ELSE.
        READ TABLE entity-fields INTO DATA(field) WITH KEY prop = name.
        IF sy-subrc <> 0 OR field-is_key = abap_false.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ name } is not a key of { entity-name }| ).
        ENDIF.
        key-field = field-name.
      ENDIF.
      IF line_exists( result[ field = key-field ] ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |A key of { entity-name } is given twice| ).
      ENDIF.
      APPEND key TO result.
    ENDLOOP.
    result = zcl_acap_draft_model=>flagged( entity = entity keys = result active = abap_true ).
    IF lines( result ) <> lines( entity-keys ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request(
        message = |{ entity-name } has { lines( entity-keys ) } key fields; the request names { lines( result ) }| ).
    ENDIF.
  ENDMETHOD.


  METHOD parse_path.
    DATA(trimmed) = condense( val = path del = `/` ).
    SPLIT trimmed AT `/` INTO TABLE DATA(segments).
    result-depth = lines( segments ).
    DATA(head) = decode( segments[ 1 ] ).
    DATA(set) = head.
    DATA(predicate) = ``.
    DATA(open) = find( val = head sub = `(` ).
    IF open >= 0.
      IF substring( val = head off = strlen( head ) - 1 len = 1 ) <> `)`.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |The key in { head } is not closed| ).
      ENDIF.
      set = substring( val = head len = open ).
      predicate = substring( val = head off = open + 1 len = strlen( head ) - open - 2 ).
      result-has_key = abap_true.
    ENDIF.
    " an unbound action or function: Total() or Reset, also written as Service.Total()
    DATA(qualifier) = service-name && `.`.
    DATA(op_head) = COND string( WHEN find( val = set sub = qualifier ) = 0 THEN substring( val = set off = strlen( qualifier ) ) ELSE set ).
    IF NOT line_exists( service-entities[ name = set ] ) AND line_exists( service-operations[ name = op_head entity = `` ] ).
      IF lines( segments ) > 1.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ segments[ 2 ] } cannot follow { op_head }| ).
      ENDIF.
      result-operation = op_head.
      result-op_args = predicate.
      CLEAR result-has_key.
      RETURN.
    ENDIF.
    READ TABLE service-entities INTO DATA(entity) WITH KEY name = set internal = abap_false.
    IF sy-subrc <> 0.
      RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No resource { set }| ).
    ENDIF.
    result-entity = set.
    IF entity-singleton = abap_true.
      IF result-has_key = abap_true.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ set } is a singleton and has no key| ).
      ENDIF.
      " one entity: the service fills in the keys of its row
      result-has_key = abap_true.
    ELSEIF result-has_key = abap_true.
      result-keys = parse_keys( predicate = predicate entity = entity ).
    ENDIF.

    DATA(index) = 2.
    " OData 4.02: Orders/A1 and Items/A1/0001, the key values as path segments. Orders/$count and an operation,
    " also written Orders/Count() or Orders/Service.Count(), are no keys; such a key value needs parentheses
    DATA(second) = COND string( WHEN lines( segments ) >= 2 THEN decode( segments[ 2 ] ) ).
    DATA(second_name) = substring_before( val = second && `(` sub = `(` ).
    IF find( val = second_name sub = qualifier ) = 0.
      second_name = substring( val = second_name off = strlen( qualifier ) ).
    ENDIF.
    IF result-has_key = abap_false AND lines( segments ) >= 2
        AND NOT ( second IS NOT INITIAL AND substring( val = second len = 1 ) = `$` )
        AND NOT line_exists( service-operations[ name = second_name entity = entity-name ] ).
      DATA(segment_keys) = entity-keys.
      IF entity-draft-root IS NOT INITIAL.
        " an active entity; a draft is addressed with parentheses
        DELETE segment_keys WHERE table_line = zcl_acap_draft_model=>flag.
      ENDIF.
      IF lines( segments ) < 1 + lines( segment_keys ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ entity-name } has { lines( segment_keys ) } key fields; give each as a path segment| ).
      ENDIF.
      DATA(segment_predicate) = ``.
      LOOP AT segment_keys INTO DATA(segment_key).
        DATA(segment_field) = entity-fields[ name = segment_key ].
        DATA(segment_value) = decode( segments[ index ] ).
        IF segment_field-edm = `Edm.String`.
          segment_value = `'` && replace( val = segment_value sub = `'` with = `''` occ = 0 ) && `'`.
        ENDIF.
        segment_predicate = segment_predicate && COND string( WHEN segment_predicate IS NOT INITIAL THEN `,` )
                         && segment_field-prop && `=` && segment_value.
        index = index + 1.
      ENDLOOP.
      result-has_key = abap_true.
      result-keys = parse_keys( predicate = segment_predicate entity = entity ).
    ENDIF.
    WHILE index <= lines( segments ).
      DATA(segment) = decode( segments[ index ] ).
      " Orders('A')/Items(...)/more: from here on it is about the item, which has to belong to the order
      IF result-nav_has_key = abap_true.
        READ TABLE entity-collections INTO DATA(stepped) WITH KEY name = result-nav.
        LOOP AT stepped-links INTO DATA(step_link).
          DATA(above_key) = VALUE #( result-keys[ field = step_link-parent_field ] OPTIONAL ).
          DATA(below_key) = VALUE #( result-nav_keys[ field = step_link-child_field ] OPTIONAL ).
          IF above_key IS NOT INITIAL AND below_key IS NOT INITIAL AND above_key-literal <> below_key-literal.
            RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |{ stepped-target } does not belong to { entity-name }| ).
          ENDIF.
        ENDLOOP.
        entity = service-entities[ name = stepped-target ].
        set = entity-name.
        result-entity = entity-name.
        result-keys = result-nav_keys.
        CLEAR: result-nav, result-nav_keys, result-nav_has_key.
      ENDIF.
      IF segment = `$count`.
        IF index <> lines( segments ) OR ( result-nav IS INITIAL AND ( result-has_key = abap_true OR index <> 2 ) )
            OR ( result-nav IS NOT INITIAL AND result-nav_has_key = abap_true )
            OR ( result-nav IS NOT INITIAL AND line_exists( entity-associations[ name = result-nav ] ) ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$count belongs to a whole collection` ).
        ENDIF.
        result-count = abap_true.
      ELSEIF segment = `$value`.
        IF result-property IS INITIAL OR index <> lines( segments ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$value belongs to a single property` ).
        ENDIF.
        result-raw_value = abap_true.
      ELSE.
        " a bound action or function: Orders('A')/Approve (an entity) or Orders/Reset (the set)
        DATA(op_segment) = COND string( WHEN find( val = segment sub = qualifier ) = 0
                                        THEN substring( val = segment off = strlen( qualifier ) ) ELSE segment ).
        DATA(op_args) = ``.
        DATA(op_open) = find( val = op_segment sub = `(` ).
        IF op_open > 0 AND substring( val = op_segment off = strlen( op_segment ) - 1 len = 1 ) = `)`.
          op_args = substring( val = op_segment off = op_open + 1 len = strlen( op_segment ) - op_open - 2 ).
          op_segment = substring( val = op_segment len = op_open ).
        ENDIF.
        DATA(on_set) = xsdbool( result-has_key = abap_false ).
        IF result-property IS INITIAL AND result-nav IS INITIAL
            AND line_exists( service-operations[ name = op_segment entity = entity-name collection = on_set ] ).
          IF index <> lines( segments ).
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ segments[ index + 1 ] } cannot follow { op_segment }| ).
          ENDIF.
          result-operation = op_segment.
          result-op_args = op_args.
          RETURN.
        ENDIF.
        IF result-has_key = abap_false OR result-property IS NOT INITIAL.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ segment } cannot follow { set }| ).
        ENDIF.
        IF result-nav IS NOT INITIAL.
          RAISE EXCEPTION not_implemented( |{ segment } after a navigation property is not implemented| ).
        ENDIF.
        DATA(nav_name) = segment.
        DATA(nav_predicate) = ``.
        DATA(nav_open) = find( val = segment sub = `(` ).
        IF nav_open > 0 AND substring( val = segment off = strlen( segment ) - 1 len = 1 ) = `)`.
          nav_name = substring( val = segment len = nav_open ).
          nav_predicate = substring( val = segment off = nav_open + 1 len = strlen( segment ) - nav_open - 2 ).
        ENDIF.
        READ TABLE entity-collections INTO DATA(composition) WITH KEY name = nav_name.
        IF sy-subrc = 0.
          result-nav = nav_name.
          IF nav_open > 0.
            READ TABLE service-entities INTO DATA(target) WITH KEY name = composition-target.
            result-nav_keys = parse_keys( predicate = nav_predicate entity = target ).
            result-nav_has_key = abap_true.
          ENDIF.
          index = index + 1.
          CONTINUE.
        ENDIF.
        " Items('A')/Order: a to-one association; the keys of the target come from the row
        IF line_exists( entity-associations[ name = nav_name ] ).
          IF nav_open > 0.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ nav_name } is a single entity and has no key| ).
          ENDIF.
          result-nav = nav_name.
          index = index + 1.
          CONTINUE.
        ENDIF.
        READ TABLE entity-fields INTO DATA(field) WITH KEY prop = segment.
        IF sy-subrc <> 0.
          READ TABLE entity-streams INTO field WITH KEY prop = segment.
          IF sy-subrc <> 0.
            RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |{ set } has no property { segment }| ).
          ENDIF.
        ENDIF.
        result-property = field-name.
      ENDIF.
      index = index + 1.
    ENDWHILE.
  ENDMETHOD.


  METHOD number.
    IF NOT matches( val = value pcre = `[0-9]{1,9}` ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ name } must be a whole number, 0 or more| ).
    ENDIF.
    result = value.
  ENDMETHOD.


  METHOD parse_select.
    SPLIT value AT `,` INTO TABLE DATA(names).
    DATA(only_navigation) = abap_false.
    LOOP AT names INTO DATA(name).
      name = condense( name ).
      IF name = `*`.
        CLEAR result.
        RETURN.
      ENDIF.
      " OData 4.02: $key stands for all key properties
      IF name = `$key`.
        LOOP AT entity-keys INTO DATA(key_name).
          IF NOT line_exists( result[ table_line = key_name ] ).
            APPEND key_name TO result.
          ENDIF.
        ENDLOOP.
        CONTINUE.
      ENDIF.
      " a navigation property in $select adds nothing: $expand decides. A stream is never part of the row
      IF line_exists( entity-collections[ name = name ] ) OR line_exists( entity-associations[ name = name ] )
          OR line_exists( entity-streams[ prop = name ] ).
        only_navigation = abap_true.
        CONTINUE.
      ENDIF.
      " a $compute property keeps its name; the caller takes it out of the list
      IF line_exists( computed[ name = name ] ).
        APPEND name TO result.
        CONTINUE.
      ENDIF.
      READ TABLE entity-fields INTO DATA(field) WITH KEY prop = name.
      IF sy-subrc <> 0.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ entity-name } has no property { name }| ).
      ENDIF.
      IF NOT line_exists( result[ table_line = field-name ] ).
        APPEND field-name TO result.
      ENDIF.
    ENDLOOP.
    " only navigation properties named: the keys (an empty list would mean all properties)
    IF result IS INITIAL AND only_navigation = abap_true.
      result = entity-keys.
    ENDIF.
  ENDMETHOD.


  METHOD parse_orderby.
    SPLIT value AT `,` INTO TABLE DATA(items).
    LOOP AT items INTO DATA(item).
      SPLIT condense( item ) AT ` ` INTO TABLE DATA(parts).
      IF lines( parts ) < 1 OR lines( parts ) > 2.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$orderby item '{ item }' is not 'property asc' or 'property desc'| ).
      ENDIF.
      DATA(direction) = COND string( WHEN lines( parts ) = 2 THEN to_lower( parts[ 2 ] ) ELSE `asc` ).
      IF direction <> `asc` AND direction <> `desc`.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$orderby direction '{ direction }' is not asc or desc| ).
      ENDIF.
      " Project/name: a property of the target of a to-one association (checked when the target is known)
      IF find( val = parts[ 1 ] sub = `/` ) > 0.
        SPLIT parts[ 1 ] AT `/` INTO TABLE DATA(path).
        DATA(path_length) = lines( path ).
        DATA(descending) = xsdbool( direction = `desc` ).
        IF path[ path_length ] = `$count`.
          " what leads to a collection is a property by now
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |$orderby { parts[ 1 ] }: { entity-name } has no collection { path[ 1 ] }| ).
        ENDIF.
        IF NOT line_exists( entity-associations[ name = path[ 1 ] ] ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |$orderby { parts[ 1 ] }: write association/property or collection/$count; { entity-name } has no such association| ).
        ENDIF.
        APPEND VALUE #( via = concat_lines_of( table = VALUE string_table( FOR p IN path FROM 1 TO path_length - 1 ( p ) ) sep = `/` )
                        field = path[ path_length ]
                        descending = descending ) TO result.
        CONTINUE.
      ENDIF.
      READ TABLE computed INTO DATA(by_computed) WITH KEY name = parts[ 1 ].
      IF sy-subrc = 0.
        APPEND VALUE #( field = by_computed-column computed = abap_true descending = xsdbool( direction = `desc` ) ) TO result.
        CONTINUE.
      ENDIF.
      READ TABLE entity-fields INTO DATA(field) WITH KEY prop = parts[ 1 ].
      IF sy-subrc <> 0.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ entity-name } has no property { parts[ 1 ] }| ).
      ENDIF.
      IF field-virtual = abap_true.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$orderby { field-prop }: a virtual property cannot be sorted| ).
      ENDIF.
      APPEND VALUE #( field = field-name descending = xsdbool( direction = `desc` ) ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD parse_query.
    SPLIT query_string AT `&` INTO TABLE DATA(pairs).
    DATA(with_apply) = abap_false.
    LOOP AT pairs INTO DATA(apply_pair) WHERE table_line IS NOT INITIAL.
      DATA(apply_name) = decode( value = substring_before( val = apply_pair && `=` sub = `=` ) plus = abap_true ).
      IF apply_name = `$apply` OR ( odata_401 = abap_true AND ( to_lower( apply_name ) = `apply` OR to_lower( apply_name ) = `$apply` ) ).
        with_apply = abap_true.
      ENDIF.
    ENDLOOP.
    " $compute first: $select, $orderby and $filter may name what it makes
    DATA expressions TYPE string_table.
    DATA(order_text) = ``.
    LOOP AT pairs INTO DATA(compute_pair) WHERE table_line IS NOT INITIAL.
      DATA(compute_eq) = find( val = compute_pair sub = `=` ).
      IF compute_eq < 0.
        CONTINUE.
      ENDIF.
      DATA(compute_name) = decode( value = substring( val = compute_pair len = compute_eq ) plus = abap_true ).
      IF odata_401 = abap_true.
        compute_name = `$` && replace( val = to_lower( compute_name ) sub = `$` with = `` ).
      ENDIF.
      DATA(compute_value) = decode( value = substring( val = compute_pair off = compute_eq + 1 ) plus = abap_true ).
      IF compute_name = `$compute`.
        IF expressions IS NOT INITIAL OR result-apply_compute IS NOT INITIAL.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$compute is given twice` ).
        ENDIF.
        IF with_apply = abap_true.
          result-apply_compute = compute_value.
        ELSE.
          APPEND compute_value TO expressions.
        ENDIF.
      ELSEIF compute_name = `$orderby` AND with_apply = abap_false.
        order_text = compute_value.
      ENDIF.
    ENDLOOP.
    DATA(source) = entity.
    TRY.
        DATA(what) = `$compute: `.
        LOOP AT expressions ASSIGNING FIELD-SYMBOL(<expression>).
          <expression> = zcl_acap_reach=>extend( EXPORTING text = <expression> service = service
                                                 CHANGING  entity = source targets = result-targets ).
        ENDLOOP.
        IF expressions IS INITIAL.
          what = `$orderby: `.
        ENDIF.
        " an expression in $orderby is a $compute property that nobody sees, a count one that the read adds
        order_text = sort_expressions( EXPORTING orderby = order_text service = service
                                       CHANGING  expressions = expressions entity = source targets = result-targets ).
        IF expressions IS NOT INITIAL.
          result-computed = zcl_acap_filter=>compute( text = concat_lines_of( table = expressions sep = `,` ) entity = source ).
        ENDIF.
      CATCH zcx_axp_http_error INTO DATA(compute_error).
        " the expression parser speaks of $filter
        RAISE EXCEPTION NEW zcx_axp_http_error(
          status  = compute_error->status
          code    = compute_error->code
          message = what && replace( val = compute_error->message sub = `$filter: ` with = `` ) ).
    ENDTRY.
    IF result-targets IS NOT INITIAL.
      result-entity = source.
    ENDIF.
    DATA(kept) = ``.
    DATA select_paths TYPE zif_acap_url=>ty_expands.
    LOOP AT pairs INTO DATA(pair) WHERE table_line IS NOT INITIAL.
      DATA(eq) = find( val = pair sub = `=` ).
      DATA(name) = ``.
      DATA(value) = ``.
      IF eq >= 0.
        name = decode( value = substring( val = pair len = eq ) plus = abap_true ).
        value = decode( value = substring( val = pair off = eq + 1 ) plus = abap_true ).
      ELSE.
        name = decode( value = pair plus = abap_true ).
      ENDIF.
      " OData 4.01: system query options without $ and in any case
      IF odata_401 = abap_true AND name IS NOT INITIAL.
        DATA(system_name) = to_lower( name ).
        IF substring( val = system_name len = 1 ) <> `$`.
          system_name = `$` && system_name.
        ENDIF.
        DATA(system_options) = VALUE string_table( ( `$expand` ) ( `$select` ) ( `$orderby` ) ( `$top` ) ( `$skip` )
                                                   ( `$skiptoken` ) ( `$count` ) ( `$format` ) ( `$filter` ) ( `$search` )
                                                   ( `$apply` ) ( `$compute` ) ( `$levels` ) ).
        IF line_exists( system_options[ table_line = system_name ] ).
          name = system_name.
        ENDIF.
      ENDIF.
      IF name <> `$skiptoken`.
        kept = kept && COND string( WHEN kept IS NOT INITIAL THEN `&` ) && pair.
      ENDIF.

      IF nested = abap_true AND ( name = `$skiptoken` OR name = `$levels` OR name = `$format` ).
        RAISE EXCEPTION not_implemented( |{ name } inside $expand is not implemented| ).
      ENDIF.
      CASE name.
        WHEN `$expand`.
          " 4.02: an empty list asks for no navigation properties
          IF condense( value ) <> ``.
            result-expand = parse_expand( value = value entity = entity ).
          ENDIF.
        WHEN `$select`.
          IF with_apply = abap_true.
            result-apply_select = value.
          ELSE.
            " Customer/name: the property inside the expanded entity. The name before the slash stays in the list
            SPLIT value AT `,` INTO TABLE DATA(selected).
            LOOP AT selected ASSIGNING FIELD-SYMBOL(<selected>) WHERE table_line CS `/`.
              <selected> = condense( <selected> ).
              DATA(nav_name) = substring_before( val = <selected> sub = `/` ).
              IF NOT line_exists( entity-collections[ name = nav_name ] ) AND NOT line_exists( entity-associations[ name = nav_name ] ).
                RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ entity-name } has no navigation property { nav_name }| ).
              ENDIF.
              READ TABLE select_paths ASSIGNING FIELD-SYMBOL(<select_path>) WITH KEY name = nav_name.
              IF sy-subrc <> 0.
                APPEND VALUE #( name = nav_name options = `$select=` ) TO select_paths ASSIGNING <select_path>.
              ELSE.
                <select_path>-options = <select_path>-options && `,`.
              ENDIF.
              <select_path>-options = <select_path>-options && substring_after( val = <selected> sub = `/` ).
              <selected> = nav_name.
            ENDLOOP.
            result-select = parse_select( value = concat_lines_of( table = selected sep = `,` ) entity = entity computed = result-computed ).
          ENDIF.
        WHEN `$orderby`.
          IF with_apply = abap_true.
            result-apply_orderby = value.
          ELSE.
            result-orderby = parse_orderby( value = order_text entity = source computed = result-computed ).
          ENDIF.
        WHEN `$top`.
          result-top = number( name = name value = value ).
          result-has_top = abap_true.
        WHEN `$skip`.
          result-skip = number( name = name value = value ).
        WHEN `$skiptoken`.
          result-skiptoken = number( name = name value = value ).
        WHEN `$count`.
          IF value = `true`.
            result-count = abap_true.
          ELSEIF value <> `false`.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$count must be true or false` ).
          ENDIF.
        WHEN `$format`.
          IF NOT matches( val = to_lower( value ) pcre = `(application/)?json.*` ).
            RAISE EXCEPTION NEW zcx_axp_http_error( status  = 406
                                                   code    = `NOT_ACCEPTABLE`
                                                   message = |$format { value } is not available; use json| ).
          ENDIF.
        WHEN `$filter`.
          IF condense( value ) = ``.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$filter is empty` ).
          ENDIF.
          result-filter = value.
        WHEN `$search`.
          IF condense( value ) = ``.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$search is empty` ).
          ENDIF.
          result-search = value.
        WHEN `$compute`.
          " read above
        WHEN `$apply`.
          IF condense( value ) = ``.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$apply is empty` ).
          ENDIF.
          result-apply = value.
        WHEN `$levels`.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$levels belongs inside $expand, as in $expand=Children($levels=2)` ).
        WHEN OTHERS.
          IF name IS NOT INITIAL AND substring( val = name len = 1 ) = `$`.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Unknown system query option { name }| ).
          ENDIF.
      ENDCASE.
    ENDLOOP.
    result-link_base = kept.
    LOOP AT select_paths INTO DATA(select_path).
      IF line_exists( result-expand[ name = select_path-name ] ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ select_path-name } is expanded: write $expand={ select_path-name }({ select_path-options })| ).
      ENDIF.
      APPEND select_path TO result-expand.
    ENDLOOP.

    " with a $select only the $compute properties it names are returned
    IF result-select IS NOT INITIAL AND result-computed IS NOT INITIAL.
      LOOP AT result-computed ASSIGNING FIELD-SYMBOL(<computed>).
        <computed>-shown = xsdbool( line_exists( result-select[ table_line = <computed>-name ] ) ).
        DELETE result-select WHERE table_line = <computed>-name.
      ENDLOOP.
      IF result-select IS INITIAL.
        result-select = entity-keys.
      ENDIF.
    ENDIF.
    LOOP AT result-computed ASSIGNING <computed> WHERE name CP `zorder_*`.
      <computed>-shown = abap_false.
    ENDLOOP.
  ENDMETHOD.


  METHOD sort_expressions.
    IF find( val = orderby pcre = `[(/ ]` ) < 0.
      RETURN orderby.
    ENDIF.
    DATA items TYPE string_table.
    LOOP AT split_top( text = orderby separator = `,` ) INTO DATA(item).
      item = condense( item ).
      DATA(expression) = item.
      DATA(direction) = ``.
      FIND PCRE `(?i)^(.*\S)\s+(asc|desc)$` IN item SUBMATCHES expression direction.
      IF matches( val = expression pcre = `(\w+/)+\$count(\(.*\))?` ) AND service-entities IS NOT INITIAL.
        item = |{ zcl_acap_reach=>extend( EXPORTING text = expression service = service
                                          CHANGING  entity = entity targets = targets ) } { direction }|.
      ELSEIF contains( val = expression pcre = `\(|\s(add|sub|mul|div|divby|mod|eq|ne|gt|ge|lt|le|in|and|or)\s|^(-|not\s)` ).
        DATA(name) = |zorder_{ lines( items ) + 1 }|.
        APPEND |{ zcl_acap_reach=>extend( EXPORTING text = expression service = service
                                          CHANGING  entity = entity targets = targets ) } as { name }| TO expressions.
        item = |{ name } { direction }|.
      ENDIF.
      APPEND item TO items.
    ENDLOOP.
    result = concat_lines_of( table = items sep = `,` ).
  ENDMETHOD.

ENDCLASS.
