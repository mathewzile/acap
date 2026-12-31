"! Paths and counts in the expressions of one request: Status/name and Items/$count. Each becomes a column of the
"! entity for this request: the view it is read from (see ZCL_ACAP_SOURCE) joins the other entity, or the children
"! counted per parent. The expression then names a plain property, so it can be sorted, computed and compared
CLASS zcl_acap_reach DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! Returns the expression with the names of the added properties. targets: the entities it reaches into; the caller
    "! has to check that the user may see all their rows. counts_only: paths stay as they are.
    "! What is inside any( ) and all( ) stays as it is
    CLASS-METHODS extend
      IMPORTING text          TYPE string
                service       TYPE zif_acap_model=>ty_service
                counts_only   TYPE abap_bool DEFAULT abap_false
      CHANGING  entity        TYPE zif_acap_model=>ty_entity
                targets       TYPE string_table
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! A $filter. The parser compares a count with a number by a sub-select; for whatever else is done with a count
    "! the entity is extended
    CLASS-METHODS filter
      IMPORTING text          TYPE string
                service       TYPE zif_acap_model=>ty_service
                computed      TYPE zif_acap_url=>ty_computeds OPTIONAL
                after         TYPE zcl_acap_filter=>ty_filter OPTIONAL
      CHANGING  entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE zcl_acap_filter=>ty_filter
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    "! The property that stands for a path. condition: the $filter in parentheses behind $count
    CLASS-METHODS property
      IMPORTING path          TYPE string
                condition     TYPE string
                service       TYPE zif_acap_model=>ty_service
      CHANGING  entity        TYPE zif_acap_model=>ty_entity
                targets       TYPE string_table
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! The view of an entity that is read from its table alone so far
    CLASS-METHODS open_view
      CHANGING entity TYPE zif_acap_model=>ty_entity.

    "! Joins a table expression once for each path; returns its alias
    CLASS-METHODS join
      IMPORTING path          TYPE string
                parent        TYPE string
                source        TYPE string
                links         TYPE zif_acap_model=>ty_links
      CHANGING  entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string.

    "! The position behind the parenthesis that closes the one at offset; quoted text does not count
    CLASS-METHODS behind_parenthesis
      IMPORTING text          TYPE string
                offset        TYPE i
      RETURNING VALUE(result) TYPE i
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_reach IMPLEMENTATION.

  METHOD extend.
    IF find( val = text sub = `/` ) < 0.
      RETURN text.
    ENDIF.
    DATA(from) = 0.
    FIND ALL OCCURRENCES OF PCRE `'(?:[^']|'')*'|(?<![\w/$])[A-Za-z_$][\w]*(?:/[\w$]+)+` IN text RESULTS DATA(found).
    LOOP AT found INTO DATA(hit).
      " inside any( ), all( ) or the filter of a count, which are taken as a whole
      IF hit-offset < from OR substring( val = text off = hit-offset len = 1 ) = `'`.
        CONTINUE.
      ENDIF.
      DATA(path) = substring( val = text off = hit-offset len = hit-length ).
      DATA(end) = hit-offset + hit-length.
      DATA(opened) = xsdbool( end < strlen( text ) AND substring( val = text && ` ` off = end len = 1 ) = `(` ).
      IF opened = abap_true AND matches( val = path pcre = `.*/(any|all)` ).
        end = behind_parenthesis( text = text offset = end ).
        result = result && substring( val = text off = from len = end - from ).
        from = end.
        CONTINUE.
      ENDIF.
      DATA(steps) = replace( val = path pcre = `^\$it/` with = `` ).
      DATA(is_count) = xsdbool( steps CP `*/$count` ).
      DATA(first) = substring_before( val = steps && `/` sub = `/` ).
      IF counts_only = abap_true AND is_count = abap_false
          OR NOT line_exists( entity-associations[ name = first ] ) AND NOT line_exists( entity-collections[ name = first ] ).
        CONTINUE.
      ENDIF.
      DATA(condition) = ``.
      IF opened = abap_true AND is_count = abap_true.
        DATA(close) = behind_parenthesis( text = text offset = end ).
        condition = condense( substring( val = text off = end + 1 len = close - end - 2 ) ).
        IF NOT condition CP `$filter=*`.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ path } takes ($filter=...) only| ).
        ENDIF.
        condition = substring( val = condition off = 8 ).
        end = close.
      ENDIF.
      result = result && substring( val = text off = from len = hit-offset - from )
            && property( EXPORTING path = steps condition = condition service = service
                         CHANGING  entity = entity targets = targets ).
      from = end.
    ENDLOOP.
    result = result && substring( val = text off = from ).
  ENDMETHOD.


  METHOD filter.
    TRY.
        result = zcl_acap_filter=>parse( text = text entity = entity service = service computed = computed after = after ).
      CATCH zcx_axp_http_error INTO DATA(refused).
        IF refused->status <> 501 OR find( val = text sub = `/$count` ) < 0.
          RAISE EXCEPTION refused.
        ENDIF.
        DATA targets TYPE string_table.
        DATA(changed) = extend( EXPORTING text = text service = service counts_only = abap_true
                                CHANGING  entity = entity targets = targets ).
        IF changed = text.
          RAISE EXCEPTION refused.
        ENDIF.
        result = zcl_acap_filter=>parse( text = changed entity = entity service = service computed = computed after = after ).
        APPEND LINES OF targets TO result-targets.
    ENDTRY.
  ENDMETHOD.


  METHOD property.
    " the same path again; the title of an added property is what it stands for
    DATA(id) = |{ path }({ condition })|.
    LOOP AT entity-fields INTO DATA(known) WHERE title = id AND name CP `zr_*`.
      RETURN known-prop.
    ENDLOOP.
    IF lines( entity-view-joins ) >= 20.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The query reaches into too many other entities` ).
    ENDIF.
    open_view( CHANGING entity = entity ).

    SPLIT path AT `/` INTO TABLE DATA(steps).
    DATA(last) = steps[ lines( steps ) ].
    DATA(hops) = lines( steps ) - COND i( WHEN last = `$count` THEN 2 ELSE 1 ).
    DATA(current) = entity.
    DATA(alias) = `p`.
    DATA(so_far) = ``.
    LOOP AT steps INTO DATA(step) TO hops.
      READ TABLE current-associations INTO DATA(association) WITH KEY name = step.
      IF sy-subrc <> 0.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = COND #( WHEN line_exists( current-collections[ name = step ] )
                            THEN |{ path }: { step } is a collection; only its $count is one value|
                            ELSE |{ path }: { current-name } has no association { step }| ) ).
      ENDIF.
      current = service-entities[ name = association-target ].
      APPEND current-name TO targets.
      so_far = |{ so_far }/{ step }|.
      alias = join( EXPORTING path = so_far parent = alias source = zcl_acap_source=>from( current ) links = association-links
                    CHANGING  entity = entity ).
    ENDLOOP.

    DATA(name) = |zr_{ lines( entity-view-columns ) }|.
    DATA(added) = VALUE zif_acap_model=>ty_field( ).
    IF last = `$count`.
      READ TABLE current-collections INTO DATA(collection) WITH KEY name = steps[ hops + 1 ].
      IF sy-subrc <> 0.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ path }: { current-name } has no collection { steps[ hops + 1 ] }| ).
      ENDIF.
      DATA(child) = service-entities[ name = collection-target ].
      APPEND child-name TO targets.
      " all children counted by their links in one go
      DATA(links) = concat_lines_of( table = VALUE string_table( FOR link IN collection-links ( |p~{ link-child_field }| ) ) sep = `, ` ).
      DATA(counted) = |SELECT { links }, COUNT( * ) AS zcnt FROM { zcl_acap_source=>from( child ) } AS p|.
      IF condition IS NOT INITIAL.
        DATA(filter) = zcl_acap_filter=>parse( text = condition entity = child service = service embedded = abap_true ).
        APPEND LINES OF filter-targets TO targets.
        counted = |{ counted } WHERE { filter-where }|.
      ENDIF.
      counted = |{ counted } GROUP BY { links }|.
      alias = join( EXPORTING path = |{ so_far }/{ id }| parent = alias source = zcl_acap_source=>named( counted )
                              links = collection-links
                    CHANGING  entity = entity ).
      added = VALUE #( path = `=` edm = `Edm.Int64` type_kind = cl_abap_typedescr=>typekind_int8 ).
      APPEND VALUE #( name = name expression = |cast( coalesce( { alias }~zcnt, 0 ) as int8 )| ) TO entity-view-columns.
    ELSE.
      READ TABLE current-fields INTO added WITH KEY prop = last.
      IF sy-subrc <> 0.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ path }: { current-name } has no property { last }| ).
      ENDIF.
      IF added-virtual = abap_true.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ path }: a virtual property is known only after the read| ).
      ENDIF.
      APPEND VALUE #( name = name alias = alias column = added-name ) TO entity-view-columns.
      IF added-of_draft = abap_true.
        added-path = `=`.
      ELSEIF added-path IS INITIAL.
        added-path = path.
        added-origin = current-source.
        added-origin_field = added-name.
      ENDIF.
      " no row there: null
      added-missing = |zn_{ alias }|.
      IF NOT line_exists( entity-view-columns[ name = added-missing ] ).
        APPEND VALUE #( name = added-missing alias = alias column = current-keys[ 1 ] is_missing = abap_true ) TO entity-view-columns.
      ENDIF.
    ENDIF.
    added-name = name.
    added-prop = name.
    added-title = id.
    added-read_only = abap_true.
    CLEAR: added-is_key, added-searchable, added-localized, added-of_draft, added-unit, added-aggregate, added-via, added-via_prop.
    APPEND added TO entity-fields.
    result = name.
  ENDMETHOD.


  METHOD open_view.
    IF entity-view-columns IS NOT INITIAL.
      RETURN.
    ENDIF.
    LOOP AT VALUE zif_acap_model=>ty_fields( ( LINES OF entity-fields ) ( LINES OF entity-streams ) ( LINES OF entity-hidden ) )
        INTO DATA(field) WHERE virtual = abap_false.
      IF NOT line_exists( entity-view-columns[ name = field-name ] ).
        APPEND VALUE #( name = field-name alias = `p` column = field-name ) TO entity-view-columns.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD join.
    " the paths of the declaration have no slash in front
    READ TABLE entity-view-joins INTO DATA(known) WITH KEY path = path.
    IF sy-subrc <> 0.
      known = VALUE #( path = path alias = |zj{ lines( entity-view-joins ) + 1 }| parent = parent source = source links = links ).
      APPEND known TO entity-view-joins.
    ENDIF.
    result = known-alias.
  ENDMETHOD.


  METHOD behind_parenthesis.
    DATA(depth) = 0.
    DATA(quoted) = abap_false.
    DATA(at) = offset.
    WHILE at < strlen( text ).
      DATA(ch) = substring( val = text off = at len = 1 ).
      at = at + 1.
      IF ch = `'`.
        quoted = xsdbool( quoted = abap_false ).
      ELSEIF quoted = abap_true.
        CONTINUE.
      ELSEIF ch = `(`.
        depth = depth + 1.
      ELSEIF ch = `)`.
        depth = depth - 1.
        IF depth = 0.
          RETURN at.
        ENDIF.
      ENDIF.
    ENDWHILE.
    RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A parenthesis is not closed` ).
  ENDMETHOD.

ENDCLASS.
