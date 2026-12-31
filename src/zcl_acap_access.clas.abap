"! What a user may do with an entity: its auth annotation (may or may not) and restrict annotation (which rows).
"! An entity without either is open.
CLASS zcl_acap_access DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    CONSTANTS:
      BEGIN OF activity,
        create TYPE string VALUE `01`,
        change TYPE string VALUE `02`,
        read   TYPE string VALUE `03`,
        delete TYPE string VALUE `06`,
      END OF activity.

    "! authority: the check to use; if omitted every entity with @auth is refused
    METHODS constructor
      IMPORTING authority TYPE REF TO zif_acap_authority OPTIONAL.

    "! The requires annotation: 403 when the user has none of the authorizations. what: the name for the message
    METHODS require
      IMPORTING requires TYPE zif_acap_model=>ty_restrictions
                activity TYPE string DEFAULT `03`
                what     TYPE string
      RAISING   zcx_axp_http_error.

    "! The requires and auth annotations of an entity: 403 when the user may not
    METHODS check
      IMPORTING entity   TYPE zif_acap_model=>ty_entity
                activity TYPE string
      RAISING   zcx_axp_http_error.

    "! The restrict annotation: the $filter condition of the rows the user may reach with this event (READ, CREATE,
    "! UPDATE, DELETE or an operation name); empty for every row. 403 when no grant covers the event.
    "! static_only: there is no row to test (an operation on the collection), so grants with where do not count
    METHODS condition
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                event         TYPE string DEFAULT `READ`
                activity      TYPE string DEFAULT `03`
                static_only   TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! base (the filter of the client) with the condition of the user added. 403 when base reaches into an
    "! entity whose rows are restricted
    METHODS restrict
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service
                event         TYPE string DEFAULT `READ`
                activity      TYPE string DEFAULT `03`
                base          TYPE zcl_acap_filter=>ty_filter OPTIONAL
      RETURNING VALUE(result) TYPE zcl_acap_filter=>ty_filter
      RAISING   zcx_axp_http_error.

    "! 403 when the user may not read an entity, or not all of its rows, that a query reaches into
    METHODS check_targets
      IMPORTING service TYPE zif_acap_model=>ty_service
                targets TYPE string_table
      RAISING   zcx_axp_http_error.

    "! True when the row (where: its keys) is one the user may reach with this event
    METHODS sees
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service
                where         TYPE string
                event         TYPE string DEFAULT `READ`
                activity      TYPE string DEFAULT `03`
      RETURNING VALUE(result) TYPE abap_bool
      RAISING   zcx_axp_http_error.

    "! 403 when it is not
    METHODS check_row
      IMPORTING entity   TYPE zif_acap_model=>ty_entity
                service  TYPE zif_acap_model=>ty_service
                where    TYPE string
                event    TYPE string
                activity TYPE string
      RAISING   zcx_axp_http_error.

    "! $user and the user attributes of a condition replaced by the values of the user
    METHODS resolve
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                condition     TYPE string
      RETURNING VALUE(result) TYPE string.

    "! $orderby cannot reach into an entity whose rows are restricted
    METHODS check_order
      IMPORTING service TYPE zif_acap_model=>ty_service
                entity  TYPE zif_acap_model=>ty_entity
                orderby TYPE zif_acap_url=>ty_orders
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    DATA authority TYPE REF TO zif_acap_authority.
    TYPES:
      BEGIN OF ty_cached,
        entity   TYPE string,
        event    TYPE string,
        activity TYPE string,
        filter   TYPE zcl_acap_filter=>ty_filter,
      END OF ty_cached.
    "! The condition of the user, parsed once: a bulk write asks for it row by row
    DATA cache TYPE HASHED TABLE OF ty_cached WITH UNIQUE KEY entity event activity.

    METHODS forbidden
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_access IMPLEMENTATION.

  METHOD constructor.
    me->authority = COND #( WHEN authority IS BOUND THEN authority ELSE NEW zcl_acap_authority( ) ).
  ENDMETHOD.


  METHOD forbidden.
    result = NEW zcx_axp_http_error( status = 403 code = `FORBIDDEN` message = message ).
  ENDMETHOD.


  METHOD require.
    IF requires IS INITIAL.
      RETURN.
    ENDIF.
    LOOP AT requires INTO DATA(needed).
      IF needed-object IS INITIAL.
        RETURN.
      ENDIF.
      DATA(fields) = VALUE string_table( ( `ACTVT=` && activity ) ( LINES OF needed-fields ) ).
      IF authority->check( object = to_upper( needed-object ) fields = fields ) = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
    RAISE EXCEPTION forbidden( |You are not authorized for { what }| ).
  ENDMETHOD.


  METHOD check.
    require( requires = entity-requires activity = activity what = entity-name ).
    IF entity-auth IS INITIAL.
      RETURN.
    ENDIF.
    DATA(fields) = VALUE string_table( ( `ACTVT=` && activity ) ).
    APPEND LINES OF entity-auth_ids TO fields.
    IF authority->check( object = to_upper( entity-auth ) fields = fields ) = abap_false.
      RAISE EXCEPTION forbidden( |You are not authorized for { entity-name } (activity { activity })| ).
    ENDIF.
  ENDMETHOD.


  METHOD condition.
    IF entity-restrictions IS INITIAL.
      RETURN.
    ENDIF.
    DATA(granted) = abap_false.
    DATA conditions TYPE string_table.
    LOOP AT entity-restrictions INTO DATA(restriction).
      DATA(covered) = xsdbool( line_exists( restriction-events[ table_line = `*` ] )
        OR line_exists( restriction-events[ table_line = event ] )
        OR ( line_exists( restriction-events[ table_line = `WRITE` ] )
             AND ( event = `CREATE` OR event = `UPDATE` OR event = `DELETE` ) ) ).
      IF covered = abap_false OR ( static_only = abap_true AND restriction-condition IS NOT INITIAL ).
        CONTINUE.
      ENDIF.
      IF restriction-object IS NOT INITIAL.
        DATA(fields) = VALUE string_table( ( `ACTVT=` && activity ) ).
        APPEND LINES OF restriction-fields TO fields.
        IF authority->check( object = to_upper( restriction-object ) fields = fields ) = abap_false.
          CONTINUE.
        ENDIF.
      ENDIF.
      granted = abap_true.
      IF restriction-condition IS INITIAL.
        RETURN.
      ENDIF.
      APPEND |({ resolve( entity = entity condition = restriction-condition ) })| TO conditions.
    ENDLOOP.
    IF granted = abap_false.
      RAISE EXCEPTION forbidden( |You are not authorized for { entity-name } ({ event })| ).
    ENDIF.
    result = concat_lines_of( table = conditions sep = ` or ` ).
  ENDMETHOD.


  METHOD restrict.
    check_targets( service = service targets = base-targets ).
    result = base.
    CLEAR result-targets.
    IF entity-restrictions IS INITIAL.
      RETURN.
    ENDIF.
    IF base IS INITIAL.
      READ TABLE cache INTO DATA(known) WITH TABLE KEY entity = entity-name event = event activity = activity.
      IF sy-subrc = 0.
        result = known-filter.
        RETURN.
      ENDIF.
    ENDIF.
    DATA(text) = condition( entity = entity event = event activity = activity ).
    IF text IS INITIAL.
      RETURN.
    ENDIF.
    " only the own drafts are read at all, and what they hold is not final: the condition is about active entities
    IF entity-draft-root IS NOT INITIAL.
      text = |({ text }) or IsActiveEntity eq false|.
    ENDIF.
    " the condition is the service's own: the entities it reaches into are not checked again
    DATA(added) = zcl_acap_filter=>parse( text = text entity = entity service = service after = base ).
    result-where = COND #( WHEN base-where IS INITIAL THEN added-where
                           ELSE |( { base-where } ) AND ( { added-where } )| ).
    result-stamps = added-stamps.
    result-numbers = added-numbers.
    result-counter = added-counter.
    result-aliased = xsdbool( base-aliased = abap_true OR added-aliased = abap_true ).
    IF base IS INITIAL.
      INSERT VALUE #( entity = entity-name event = event activity = activity filter = result ) INTO TABLE cache.
    ENDIF.
  ENDMETHOD.


  METHOD check_targets.
    LOOP AT targets INTO DATA(name).
      READ TABLE service-entities INTO DATA(target) WITH KEY name = name.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      " who may not read an entity must not find out its values by filtering or sorting either
      check( entity = target activity = activity-read ).
      IF condition( target ) IS NOT INITIAL.
        RAISE EXCEPTION forbidden( |The rows of { name } are restricted: a query cannot reach into it| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD sees.
    DATA(filter) = restrict( entity = entity service = service event = event activity = activity ).
    result = abap_true.
    IF filter-where IS NOT INITIAL.
      result = xsdbool( zcl_acap_query=>count_rows( entity = entity filter = filter extra = where ) > 0 ).
    ENDIF.
  ENDMETHOD.


  METHOD check_row.
    IF sees( entity = entity service = service where = where event = event activity = activity ) = abap_false.
      RAISE EXCEPTION forbidden( |You are not authorized for this { entity-name } ({ event })| ).
    ENDIF.
  ENDMETHOD.


  METHOD resolve.
    result = condition.
    " <property> in $user.<attribute>: one literal per value; no values, no row
    DO.
      FIND PCRE `([A-Za-z_][A-Za-z0-9_/]*)\s+in\s+\$user\.([A-Za-z][A-Za-z0-9_]*)` IN result
        MATCH OFFSET DATA(off) MATCH LENGTH DATA(len) SUBMATCHES DATA(property) DATA(attribute).
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      DATA(edm) = VALUE string( entity-fields[ prop = property ]-edm DEFAULT `Edm.String` ).
      DATA(literals) = VALUE string_table( ).
      LOOP AT authority->attribute( attribute ) INTO DATA(value).
        IF edm = `Edm.String`.
          APPEND |'{ replace( val = value sub = `'` with = `''` occ = 0 ) }'| TO literals.
        ELSEIF matches( val = value pcre = `-?[0-9]+(\.[0-9]+)?|[0-9]{4}-[0-9]{2}-[0-9]{2}` ).
          APPEND value TO literals.
        ENDIF.
      ENDLOOP.
      DATA(replacement) = COND string( WHEN literals IS INITIAL THEN |({ property } eq null and { property } ne null)|
                                       ELSE |{ property } in ({ concat_lines_of( table = literals sep = `,` ) })| ).
      result = substring( val = result len = off ) && replacement && substring( val = result off = off + len ).
    ENDDO.
    DATA(user) = replace( val = |{ cl_abap_context_info=>get_user_technical_name( ) }| sub = `'` with = `''` occ = 0 ).
    result = replace( val = result pcre = `\$user(?![.A-Za-z0-9_])` with = |'{ user }'| occ = 0 ).
  ENDMETHOD.



  METHOD check_order.
    DATA targets TYPE string_table.
    LOOP AT orderby INTO DATA(order) WHERE via IS NOT INITIAL.
      DATA(current) = entity.
      SPLIT order-via AT `/` INTO TABLE DATA(steps).
      LOOP AT steps INTO DATA(step) WHERE table_line IS NOT INITIAL.
        READ TABLE current-associations INTO DATA(association) WITH KEY name = step.
        IF sy-subrc <> 0.
          EXIT.
        ENDIF.
        APPEND association-target TO targets.
        current = service-entities[ name = association-target ].
      ENDLOOP.
    ENDLOOP.
    check_targets( service = service targets = targets ).
  ENDMETHOD.

ENDCLASS.
