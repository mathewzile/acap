"! The database reads of ACAP: conditions, ORDER BY and joins, and the SELECTs built from them
CLASS zcl_acap_query DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! The column that has X when the $compute value of this column is NULL
    CLASS-METHODS null_flag
      IMPORTING column        TYPE string
      RETURNING VALUE(result) TYPE string.

    "! A value of a field as an ABAP SQL literal (strings, whole numbers, dates, GUIDs)
    CLASS-METHODS field_literal
      IMPORTING field         TYPE zif_acap_model=>ty_field
                value         TYPE any
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! Two conditions joined with AND; either may be empty
    CLASS-METHODS combine
      IMPORTING first         TYPE string
                second        TYPE string
      RETURNING VALUE(result) TYPE string.

    "! The condition on the child that a composition makes of the parent row: child_field = value AND ...
    CLASS-METHODS link_where
      IMPORTING parent        TYPE zif_acap_model=>ty_entity
                composition   TYPE zif_acap_model=>ty_composition
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! The conditions on the child that a navigation makes of many parent rows. Each combination of link values
    "! is named once; a condition holds at most block of them, so that no statement grows with the number of
    "! parents (0: 1000 values of one link field, 500 combinations of several)
    CLASS-METHODS link_conditions
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                composition   TYPE zif_acap_model=>ty_composition
                rows          TYPE ANY TABLE
                block         TYPE i DEFAULT 0
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_axp_http_error.

    "! A key value as an ABAP SQL literal; only what the field type allows gets through
    CLASS-METHODS sql_literal
      IMPORTING field         TYPE zif_acap_model=>ty_field
                key           TYPE zif_acap_url=>ty_key
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! Rows that meet the conditions
    CLASS-METHODS count_rows
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                filter        TYPE zcl_acap_filter=>ty_filter OPTIONAL
                extra         TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE i
      RAISING   zcx_axp_http_error.

    CLASS-METHODS where_key
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! The ORDER BY list: what was asked for, then the keys so that paging is stable
    "! service: needed when $orderby goes through an association (Project/name)
    CLASS-METHODS order_by
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                orderby       TYPE zif_acap_url=>ty_orders
                service       TYPE zif_acap_model=>ty_service OPTIONAL
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! The joins an $orderby through associations needs: LEFT OUTER JOIN target AS o1 ON ...; empty if none.
    "! The entity is then read as p.
    CLASS-METHODS joins
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                orderby       TYPE zif_acap_url=>ty_orders
                service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! Puts p~ before every property of the entity in a condition, outside quotes
    CLASS-METHODS qualify
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                text          TYPE string
      RETURNING VALUE(result) TYPE string.

    "! (key) or (name=value,name=value), as in a URL
    CLASS-METHODS key_text
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
      RETURNING VALUE(result) TYPE string.

    CLASS-METHODS select_rows
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                names         TYPE string_table
                where         TYPE string
                filter        TYPE zcl_acap_filter=>ty_filter OPTIONAL
                order         TYPE string
                rows          TYPE i
                skip          TYPE i
                joins         TYPE string OPTIONAL
                " fields to group by: the result holds these fields and cnt, the number of rows of each group
                count_by      TYPE string_table OPTIONAL
                " $compute: each is read into its own column next to those of the entity
                computed      TYPE zif_acap_url=>ty_computeds OPTIONAL
                " $skip and $top per parent: the link fields; the rows are numbered within each in the order above
                per           TYPE string_table OPTIONAL
                per_skip      TYPE i DEFAULT 0
                per_top       TYPE i OPTIONAL
                per_has_top   TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE REF TO data
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    TYPES:
      "! One table an $orderby joins: a to-one association (path Project/Owner)
      BEGIN OF ty_join,
        path   TYPE string,
        alias  TYPE string,
        parent TYPE string,
        source TYPE string,
        links  TYPE zif_acap_model=>ty_composition-links,
      END OF ty_join.

    TYPES ty_joins TYPE STANDARD TABLE OF ty_join WITH EMPTY KEY.

    "! The field a link starts from: one of the entity, or a column that only links use
    CLASS-METHODS link_field
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                name          TYPE string
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_field.

    "! Writes a database error to the application log (ZACAP) and returns a 500 that does not repeat it
    CLASS-METHODS database_failure
      IMPORTING what          TYPE string
                error         TYPE REF TO cx_root
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.

    "! The tables an $orderby joins, one LEFT OUTER JOIN each, in the order they are first needed
    CLASS-METHODS plan
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                orderby       TYPE zif_acap_url=>ty_orders
                service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE ty_joins
      RAISING   zcx_axp_http_error.

    "! The entity a path of to-one associations ends at
    CLASS-METHODS target_of
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                via           TYPE string
                service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_entity
      RAISING   zcx_axp_http_error.

    "! The query of select_rows as one WITH: the rows with their sort values, numbered within each parent, then
    "! those of the wanted numbers, ordered by parent and number
    CLASS-METHODS per_parent_statement
      IMPORTING columns       TYPE string
                output        TYPE string
                from_source   TYPE string
                condition     TYPE string
                group         TYPE string
                order         TYPE string
                computed      TYPE zif_acap_url=>ty_computeds
                per           TYPE string_table
                skip          TYPE i
                top           TYPE i
                has_top       TYPE abap_bool
      RETURNING VALUE(result) TYPE string.

    "! A table of the entity with a column for each $compute property
    CLASS-METHODS computed_table
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                computed      TYPE zif_acap_url=>ty_computeds
      RETURNING VALUE(result) TYPE REF TO data.

    "! A table of the given fields of an entity and cnt (an integer)
    CLASS-METHODS count_table
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                fields        TYPE string_table
      RETURNING VALUE(result) TYPE REF TO data.

    CLASS-METHODS select_part
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                names         TYPE string_table
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_acap_query IMPLEMENTATION.

  METHOD null_flag.
    result = column && `_null`.
  ENDMETHOD.


  METHOD field_literal.
    CASE field-edm.
      WHEN `Edm.String`.
        result = cl_abap_dyn_prg=>quote_str( |{ value }| ).
      WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
        result = |{ value }|.
      WHEN `Edm.Date` OR `Edm.Guid`.
        " a GUID as the 32 hex digits of the column, as a key condition writes it
        result = cl_abap_dyn_prg=>quote_str( |{ value }| ).
      WHEN `Edm.Boolean`.
        result = COND #( WHEN value = abap_true THEN `'X'` ELSE `' '` ).
      WHEN OTHERS.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                               code    = `NOT_IMPLEMENTED`
                                               message = |A composition over { field-prop } of type { field-edm } is not implemented| ).
    ENDCASE.
  ENDMETHOD.


  METHOD combine.
    IF first IS INITIAL.
      result = second.
    ELSEIF second IS INITIAL.
      result = first.
    ELSE.
      result = |( { first } ) AND ( { second } )|.
    ENDIF.
  ENDMETHOD.


  METHOD link_field.
    READ TABLE entity-fields INTO result WITH KEY name = name.
    IF sy-subrc <> 0.
      result = entity-hidden[ name = name ].
    ENDIF.
  ENDMETHOD.


  METHOD link_where.
    LOOP AT composition-links INTO DATA(link).
      DATA(field) = link_field( entity = parent name = link-parent_field ).
      ASSIGN COMPONENT link-parent_field OF STRUCTURE row->* TO FIELD-SYMBOL(<value>).
      result = result && COND string( WHEN result IS NOT INITIAL THEN ` AND ` )
            && |{ link-child_field } = { field_literal( field = field value = <value> ) }|.
    ENDLOOP.
  ENDMETHOD.


  METHOD link_conditions.
    DATA(composite) = xsdbool( lines( composition-links ) > 1 ).
    DATA(size) = COND i( WHEN block > 0 THEN block WHEN composite = abap_true THEN 500 ELSE 1000 ).
    DATA seen TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.
    DATA terms TYPE string_table.
    LOOP AT rows ASSIGNING FIELD-SYMBOL(<parent>).
      DATA(term) = ``.
      LOOP AT composition-links INTO DATA(link).
        ASSIGN COMPONENT link-parent_field OF STRUCTURE <parent> TO FIELD-SYMBOL(<value>).
        DATA(literal) = field_literal( field = link_field( entity = entity name = link-parent_field ) value = <value> ).
        term = COND #( WHEN composite = abap_false THEN literal
                       ELSE term && COND string( WHEN term IS NOT INITIAL THEN ` AND ` ) && |{ link-child_field } = { literal }| ).
      ENDLOOP.
      INSERT term INTO TABLE seen.
      IF sy-subrc = 0.
        APPEND COND #( WHEN composite = abap_true THEN |( { term } )| ELSE term ) TO terms.
      ENDIF.
    ENDLOOP.
    DATA(from) = 1.
    WHILE from <= lines( terms ).
      DATA(part) = VALUE string_table( FOR i = from WHILE i <= nmin( val1 = from + size - 1 val2 = lines( terms ) ) ( terms[ i ] ) ).
      APPEND COND #( WHEN composite = abap_true
                     THEN concat_lines_of( table = part sep = ` OR ` )
                     ELSE |{ composition-links[ 1 ]-child_field } IN ( { concat_lines_of( table = part sep = `, ` ) } )| ) TO result.
      from = from + size.
    ENDWHILE.
  ENDMETHOD.


  METHOD sql_literal.
    CASE field-edm.
      WHEN `Edm.String`.
        IF key-is_string = abap_false.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } is a string: write it in quotes| ).
        ENDIF.
        " a value the field cannot hold names no entity; the database would refuse it
        IF ( field-length > 0 AND strlen( key-literal ) > field-length )
            OR ( field-type_kind = cl_abap_typedescr=>typekind_num AND NOT matches( val = key-literal pcre = `[0-9]*` ) ).
          RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No entity has { field-prop } '{ key-literal }'| ).
        ENDIF.
        result = cl_abap_dyn_prg=>quote_str( key-literal ).

      WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
        IF key-is_string = abap_true OR NOT matches( val = key-literal pcre = `-?[0-9]{1,18}` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } must be a whole number| ).
        ENDIF.
        result = key-literal.

      WHEN `Edm.Boolean`.
        IF key-is_string = abap_true OR ( key-literal <> `true` AND key-literal <> `false` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } must be true or false| ).
        ENDIF.
        result = COND #( WHEN key-literal = `true` THEN `'X'` ELSE `' '` ).

      WHEN `Edm.Date`.
        IF key-is_string = abap_true OR NOT matches( val = key-literal pcre = `[0-9]{4}-[0-9]{2}-[0-9]{2}` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } must be a date like 2026-12-31| ).
        ENDIF.
        result = cl_abap_dyn_prg=>quote_str( replace( val = key-literal sub = `-` with = `` occ = 0 ) ).

      WHEN `Edm.DateTimeOffset`.
        " 2026-12-31T12:00:00.1234567Z; a character literal like 2026-12-31 12:00:00.1234567 is a utclong value
        IF key-is_string = abap_true
            OR NOT matches( val = key-literal pcre = `[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,7})?Z` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } must be a timestamp like 2026-12-31T12:00:00Z| ).
        ENDIF.
        result = cl_abap_dyn_prg=>quote_str( replace( val = replace( val = key-literal sub = `T` with = ` ` ) sub = `Z` with = `` ) ).

      WHEN `Edm.Decimal`.
        " a decimal literal is refused in a dynamic condition; a character literal is converted for the column
        IF key-is_string = abap_true OR NOT matches( val = key-literal pcre = `-?[0-9]{1,30}(\.[0-9]{1,30})?` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } must be a number like 12.50| ).
        ENDIF.
        result = cl_abap_dyn_prg=>quote_str( key-literal ).

      WHEN `Edm.TimeOfDay`.
        IF key-is_string = abap_true OR NOT matches( val = key-literal pcre = `[0-9]{2}:[0-9]{2}:[0-9]{2}` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } must be a time like 12:30:00| ).
        ENDIF.
        result = cl_abap_dyn_prg=>quote_str( replace( val = key-literal sub = `:` with = `` occ = 0 ) ).

      WHEN `Edm.Guid`.
        " as in OData and CAP the value is written without quotes; quotes are accepted too
        IF NOT matches( val = key-literal pcre = `[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } must be a GUID like 1b2c3d4e-0000-4000-8000-123456789abc| ).
        ENDIF.
        " a character literal of 32 hex digits is converted for a raw(16) column
        result = cl_abap_dyn_prg=>quote_str( to_upper( replace( val = key-literal sub = `-` with = `` occ = 0 ) ) ).

      WHEN `Edm.Double` OR `Edm.Single`.
        " a character literal is converted for a floating point column, as for a decimal
        IF key-is_string = abap_true OR NOT matches( val = key-literal pcre = `-?[0-9]{1,30}(\.[0-9]{1,30})?([eE][+-]?[0-9]{1,3})?` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } must be a number like 1.5 or 1.5E3| ).
        ENDIF.
        result = cl_abap_dyn_prg=>quote_str( key-literal ).

      WHEN `Edm.Binary`.
        " binary'AQID': base64url between quotes; a character literal of hex digits is converted for a raw column
        IF key-is_string = abap_true OR NOT matches( val = key-literal pcre = `binary'[A-Za-z0-9_=-]*'` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop } must be binary'...' with base64url text, like binary'AQID'| ).
        ENDIF.
        DATA(base64) = replace( val = replace( val = substring( val = key-literal off = 7 len = strlen( key-literal ) - 8 )
                                               sub = `-` with = `+` occ = 0 )
                                sub = `_` with = `/` occ = 0 ).
        base64 = replace( val = base64 sub = `=` with = `` occ = 0 ).
        base64 = base64 && substring( val = `==` len = ( 4 - strlen( base64 ) MOD 4 ) MOD 4 ).
        TRY.
            DATA(bytes) = cl_web_http_utility=>decode_x_base64( base64 ).
          CATCH cx_root.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Key { field-prop }: { key-literal } is not base64url| ).
        ENDTRY.
        IF bytes IS INITIAL OR ( field-length > 0 AND xstrlen( bytes ) <> field-length ).
          RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No entity has { field-prop } { key-literal }| ).
        ENDIF.
        result = cl_abap_dyn_prg=>quote_str( |{ bytes }| ).

      WHEN OTHERS.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                               code    = `NOT_IMPLEMENTED`
                                               message = |A key of type { field-edm } is not implemented yet| ).
    ENDCASE.
  ENDMETHOD.


  METHOD count_rows.
    DATA(source) = zcl_acap_source=>from( entity ).
    DATA(where) = combine( first = filter-where second = extra ).
    zcl_acap_filter=>host_values( EXPORTING filter = filter
                                  IMPORTING u1 = DATA(u1) u2 = DATA(u2) u3 = DATA(u3) u4 = DATA(u4)
                                            d1 = DATA(d1) d2 = DATA(d2) d3 = DATA(d3) d4 = DATA(d4) ).
    DATA(from_source) = source && COND string( WHEN filter-aliased = abap_true THEN ` AS p` ).
    DATA(statement) = |SELECT COUNT( * ) AS total FROM { from_source }{ COND string( WHEN where IS NOT INITIAL THEN | WHERE { where }| ) }|.
    TRY.
        IF zcl_acap_source=>needs_with( statement ) = abap_true.
          TYPES: BEGIN OF ty_total,
                   total TYPE i,
                 END OF ty_total.
          DATA totals TYPE STANDARD TABLE OF ty_total WITH EMPTY KEY.
          DATA(full) = zcl_acap_source=>with( statement ).
          WITH (full) INTO CORRESPONDING FIELDS OF TABLE @totals.
          result = totals[ 1 ]-total.
        ELSE.
          SELECT COUNT( * ) FROM (from_source) WHERE (where) INTO @result.
        ENDIF.
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_error INTO DATA(error).
        IF where IS NOT INITIAL.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |The filter could not be run: { error->get_text( ) }| ).
        ENDIF.
        RAISE EXCEPTION database_failure( what = |Counting { entity-name }| error = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD where_key.
    LOOP AT keys INTO DATA(key).
      DATA(field) = entity-fields[ name = key-field ].
      DATA(literal) = sql_literal( field = field key = key ).
      DATA(term) = |{ field-name } = { literal }|.
      " a row without a target shows the empty key of it: the URL made of that key finds the row again
      IF field-path IS NOT INITIAL AND matches( val = key-literal pcre = `0*` ).
        term = |( { term } OR { field-name } IS NULL )|.
      ENDIF.
      result = result && COND string( WHEN result IS NOT INITIAL THEN ` AND ` ) && term.
    ENDLOOP.
  ENDMETHOD.


  METHOD order_by.
    DATA(joined) = COND ty_joins( WHEN orderby IS NOT INITIAL THEN plan( entity = entity orderby = orderby service = service ) ).
    " with joins every column says which table it is of
    DATA(prefix) = COND string( WHEN joined IS NOT INITIAL THEN `p~` ).
    DATA(done) = VALUE string_table( ).
    LOOP AT orderby INTO DATA(order).
      DATA(column) = COND string( WHEN order-computed = abap_true THEN order-field ELSE prefix && order-field ).
      IF order-via IS NOT INITIAL.
        DATA(target) = target_of( entity = entity via = order-via service = service ).
        READ TABLE target-fields INTO DATA(target_field) WITH KEY prop = order-field.
        IF sy-subrc <> 0.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$orderby: { target-name } has no property { order-field }| ).
        ENDIF.
        column = |{ joined[ path = order-via ]-alias }~{ target_field-name }|.
      ENDIF.
      result = result && COND string( WHEN result IS NOT INITIAL THEN `, ` )
            && |{ column } { COND string( WHEN order-descending = abap_true THEN `DESCENDING` ELSE `ASCENDING` ) }|.
      APPEND order-field TO done.
    ENDLOOP.
    LOOP AT entity-keys INTO DATA(key).
      IF NOT line_exists( done[ table_line = key ] ).
        result = result && COND string( WHEN result IS NOT INITIAL THEN `, ` ) && |{ prefix }{ key } ASCENDING|.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD joins.
    LOOP AT COND ty_joins( WHEN orderby IS NOT INITIAL THEN plan( entity = entity orderby = orderby service = service ) ) INTO DATA(join).
      result = result && | LEFT OUTER JOIN { join-source } AS { join-alias } ON |.
      LOOP AT join-links INTO DATA(link).
        result = result && COND string( WHEN sy-tabix > 1 THEN ` AND ` )
              && |{ join-alias }~{ link-child_field } = { join-parent }~{ link-parent_field }|.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD qualify.
    DATA(fields) = VALUE string_table( FOR f IN entity-fields ( f-name ) ).
    fields = VALUE #( BASE fields FOR h IN entity-hidden WHERE ( of_draft = abap_true ) ( h-name ) ).
    DATA(length) = strlen( text ).
    DATA(index) = 0.
    DATA(quoted) = abap_false.
    WHILE index < length.
      DATA(ch) = substring( val = text off = index len = 1 ).
      IF ch = `'`.
        quoted = xsdbool( quoted = abap_false ).
        result = result && ch.
        index = index + 1.
      ELSEIF quoted = abap_false AND matches( val = ch pcre = `[A-Za-z_]` ).
        DATA(word) = ``.
        DATA(start) = index.
        WHILE index < length AND matches( val = substring( val = text off = index len = 1 ) pcre = `[A-Za-z0-9_]` ).
          word = word && substring( val = text off = index len = 1 ).
          index = index + 1.
        ENDWHILE.
        DATA(before) = COND string( WHEN start > 0 THEN substring( val = text off = start - 1 len = 1 ) ).
        DATA(after) = COND string( WHEN index < length THEN substring( val = text off = index len = 1 ) ).
        IF before <> `~` AND before <> `@` AND after <> `~` AND after <> `(`
            AND line_exists( fields[ table_line = to_lower( word ) ] ).
          result = result && `p~` && word.
        ELSE.
          result = result && word.
        ENDIF.
      ELSE.
        result = result && ch.
        index = index + 1.
      ENDIF.
    ENDWHILE.
  ENDMETHOD.


  METHOD key_text.
    " a singleton is addressed by its name alone
    IF entity-singleton = abap_true.
      RETURN.
    ENDIF.
    LOOP AT keys INTO DATA(key).
      DATA(value) = COND string( WHEN entity-fields[ name = key-field ]-edm = `Edm.Guid`
                                 THEN to_lower( key-literal )
                                 WHEN key-is_string = abap_true
                                 THEN |'{ replace( val = key-literal sub = `'` with = `''` occ = 0 ) }'|
                                 ELSE key-literal ).
      IF lines( keys ) = 1.
        result = |({ value })|.
      ELSE.
        result = result && COND string( WHEN result IS INITIAL THEN `(` ELSE `,` )
              && |{ entity-fields[ name = key-field ]-prop }={ value }|.
      ENDIF.
    ENDLOOP.
    IF lines( keys ) > 1.
      result = result && `)`.
    ENDIF.
  ENDMETHOD.


  METHOD database_failure.
    NEW zcl_acap_log( )->write( method = `SQL` path = what status = 500 millis = 0 user = |{ sy-uname }|
                                text = error->get_text( ) ).
    result = zcx_axp_http_error=>internal( message = |{ what } failed; the details are in the application log ZACAP| ).
  ENDMETHOD.


  METHOD plan.
    LOOP AT orderby INTO DATA(order) WHERE via IS NOT INITIAL.
      DATA(current) = entity.
      DATA(parent_alias) = `p`.
      DATA(path) = ``.
      SPLIT order-via AT `/` INTO TABLE DATA(steps).
      LOOP AT steps INTO DATA(step) WHERE table_line IS NOT INITIAL.
        path = path && COND string( WHEN path IS NOT INITIAL THEN `/` ) && step.
        READ TABLE current-associations INTO DATA(association) WITH KEY name = step.
        IF sy-subrc <> 0.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$orderby: { current-name } has no association { step }| ).
        ENDIF.
        READ TABLE service-entities INTO DATA(target) WITH KEY name = association-target.
        IF sy-subrc <> 0.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$orderby: { step } leads to an entity the service does not have| ).
        ENDIF.
        IF NOT line_exists( result[ path = path ] ).
          APPEND VALUE #( path = path alias = |o{ lines( result ) + 1 }| parent = parent_alias
                          source = zcl_acap_source=>from( target ) links = association-links ) TO result.
        ENDIF.
        parent_alias = result[ path = path ]-alias.
        current = target.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD target_of.
    result = entity.
    SPLIT via AT `/` INTO TABLE DATA(steps).
    LOOP AT steps INTO DATA(step) WHERE table_line IS NOT INITIAL.
      result = service-entities[ name = result-associations[ name = step ]-target ].
    ENDLOOP.
  ENDMETHOD.


  METHOD select_rows.
    DATA(table) = to_upper( entity-source ).
    DATA(columns) = select_part( entity = entity names = names ).
    IF count_by IS INITIAL AND computed IS INITIAL.
      IF entity-view IS INITIAL AND entity-draft-sql IS INITIAL.
        CREATE DATA result TYPE STANDARD TABLE OF (table).
      ELSE.
        result = zcl_acap_source=>table_of( entity ).
      ENDIF.
    ELSEIF count_by IS INITIAL.
      result = computed_table( entity = entity computed = computed ).
    ELSE.
      " one row per value of the link fields, with the number of rows in cnt
      result = count_table( entity = entity fields = count_by ).
      columns = concat_lines_of( table = count_by sep = `, ` ) && `, COUNT( * ) AS cnt`.
    ENDIF.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    ASSIGN result->* TO <rows>.
    IF rows <= 0.
      RETURN.
    ENDIF.
    " host variables of the date and time values of a $filter
    zcl_acap_filter=>host_values( EXPORTING filter = filter
                                  IMPORTING u1 = DATA(u1) u2 = DATA(u2) u3 = DATA(u3) u4 = DATA(u4)
                                            d1 = DATA(d1) d2 = DATA(d2) d3 = DATA(d3) d4 = DATA(d4) ).
    " a filter with sub-selects refers to the entity as p
    DATA(from_source) = zcl_acap_source=>from( entity )
                     && COND string( WHEN filter-aliased = abap_true OR joins IS NOT INITIAL OR computed IS NOT INITIAL THEN ` AS p` )
                     && joins.
    " the names of the columns as a query around this one sees them
    DATA(output) = columns.
    LOOP AT computed INTO DATA(shown_item).
      output = |{ output }, { shown_item-column }, { null_flag( shown_item-column ) }|.
    ENDLOOP.
    DATA(condition) = where.
    IF joins IS NOT INITIAL.
      " ordered through an association: the entity is p, so its columns and conditions say so
      SPLIT columns AT `, ` INTO TABLE DATA(column_list).
      columns = concat_lines_of( table = VALUE string_table( FOR c IN column_list ( `p~` && c ) ) sep = `, ` ).
      condition = qualify( entity = entity text = where ).
    ENDIF.
    LOOP AT computed INTO DATA(item).
      " a value made of a missing field of another entity is NULL; ATC refuses INDICATORS (...) in a SELECT here
      columns = |{ columns }, { item-sql } AS { item-column }, |
             && |case when { item-sql } is null then 'X' else ' ' end AS { null_flag( item-column ) }|.
    ENDLOOP.
    DATA(group) = COND string( WHEN count_by IS NOT INITIAL THEN concat_lines_of( table = count_by sep = `, ` ) ).
    TRY.
        IF per IS NOT INITIAL.
          DATA(statement) = per_parent_statement( columns = columns output = output from_source = from_source
                                                  condition = condition group = group order = order computed = computed
                                                  per = per skip = per_skip top = per_top has_top = per_has_top ).
          statement = zcl_acap_source=>with( statement ).
          WITH (statement)
            INTO CORRESPONDING FIELDS OF TABLE @<rows>
            UP TO @rows ROWS.
        ELSEIF zcl_acap_source=>needs_with( |{ from_source } { condition }| ) = abap_true.
          statement = zcl_acap_source=>with( |SELECT { columns } FROM { from_source }|
                   && COND string( WHEN condition IS NOT INITIAL THEN | WHERE { condition }| )
                   && COND string( WHEN group IS NOT INITIAL THEN | GROUP BY { group }| )
                   && COND string( WHEN order IS NOT INITIAL THEN | ORDER BY { order }| ) ).
          IF order IS INITIAL.
            WITH (statement)
              INTO CORRESPONDING FIELDS OF TABLE @<rows>
              UP TO @rows ROWS.
          ELSE.
            WITH (statement)
              INTO CORRESPONDING FIELDS OF TABLE @<rows>
              UP TO @rows ROWS OFFSET @skip.
          ENDIF.
        ELSEIF group IS INITIAL.
          SELECT (columns) FROM (from_source)
            WHERE (condition)
            ORDER BY (order)
            INTO CORRESPONDING FIELDS OF TABLE @<rows>
            UP TO @rows ROWS OFFSET @skip.
        ELSE.
          SELECT (columns) FROM (from_source)
            WHERE (condition)
            GROUP BY (group)
            ORDER BY (order)
            INTO CORRESPONDING FIELDS OF TABLE @<rows>
            UP TO @rows ROWS OFFSET @skip.
        ENDIF.
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_error INTO DATA(error).
        IF filter-where IS NOT INITIAL OR computed IS NOT INITIAL.
          " a division by zero, an overflow or a combination the database refuses
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |The query could not be run: { error->get_text( ) }| ).
        ENDIF.
        RAISE EXCEPTION database_failure( what = |Reading { entity-name }| error = error ).
    ENDTRY.
  ENDMETHOD.


  METHOD per_parent_statement.
    DATA(inner) = columns.
    DATA(window) = ``.
    DATA sorts TYPE string_table.
    SPLIT order AT `, ` INTO TABLE sorts.
    LOOP AT sorts INTO DATA(sort).
      DATA(number) = sy-tabix.
      DATA(blank) = find( val = sort sub = ` ` occ = -1 ).
      DATA(expression) = substring( val = sort len = blank ).
      DATA(direction) = substring( val = sort off = blank + 1 ).
      " over( ) takes plain column names only: every other sort value gets a column of its own
      IF NOT line_exists( computed[ column = expression ] ).
        inner = |{ inner }, { expression } AS zs{ number }|.
        expression = |zs{ number }|.
      ENDIF.
      window = window && COND string( WHEN window IS NOT INITIAL THEN `, ` ) && |{ expression } { direction }|.
    ENDLOOP.
    DATA(links) = concat_lines_of( table = per sep = `, ` ).
    DATA(wanted) = |zrn > { skip }|.
    IF has_top = abap_true.
      " skip and top may each be large: their sum needs more than 4 bytes
      DATA(last) = CONV int8( skip ) + top.
      wanted = |{ wanted } AND zrn <= { nmin( val1 = last val2 = CONV int8( 2147483647 ) ) }|.
    ENDIF.
    result = |+b AS ( SELECT { inner } FROM { from_source } WHERE { condition }|
          && COND string( WHEN group IS NOT INITIAL THEN | GROUP BY { group }| )
          && | ), +c AS ( SELECT { output }, row_number( ) over( PARTITION BY { links } ORDER BY { window } ) AS zrn FROM +b ) |
          && |SELECT { output } FROM +c WHERE { wanted } ORDER BY { links }, zrn|.
  ENDMETHOD.


  METHOD computed_table.
    DATA(structure) = zcl_acap_source=>row_type( entity ).
    DATA components TYPE cl_abap_structdescr=>component_table.
    LOOP AT structure->get_components( ) INTO DATA(existing).
      APPEND existing TO components.
    ENDLOOP.
    LOOP AT computed INTO DATA(item).
      DATA element TYPE REF TO cl_abap_datadescr.
      CASE item-edm.
        WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
          element = cl_abap_elemdescr=>get_int8( ).
        WHEN `Edm.Decimal`.
          " the type the expression is cast to
          element = cl_abap_elemdescr=>get_p( p_length = 16 p_decimals = 6 ).
        WHEN `Edm.Double` OR `Edm.Single`.
          element = cl_abap_elemdescr=>get_f( ).
        WHEN `Edm.DateTimeOffset`.
          element = cl_abap_elemdescr=>get_utclong( ).
        WHEN `Edm.Date`.
          element = cl_abap_elemdescr=>get_d( ).
        WHEN `Edm.Boolean`.
          element = cl_abap_elemdescr=>get_c( 1 ).
        WHEN OTHERS.
          element = cl_abap_elemdescr=>get_string( ).
      ENDCASE.
      APPEND VALUE #( name = to_upper( item-column ) type = element ) TO components.
      APPEND VALUE #( name = to_upper( null_flag( item-column ) ) type = cl_abap_elemdescr=>get_c( 1 ) ) TO components.
    ENDLOOP.
    DATA(table) = cl_abap_tabledescr=>create( cl_abap_structdescr=>create( components ) ).
    CREATE DATA result TYPE HANDLE table.
  ENDMETHOD.


  METHOD count_table.
    DATA(structure) = zcl_acap_source=>row_type( entity ).
    DATA components TYPE cl_abap_structdescr=>component_table.
    LOOP AT fields INTO DATA(field_name).
      APPEND VALUE #( name = to_upper( field_name )
                      type = CAST cl_abap_datadescr( structure->get_component_type( to_upper( field_name ) ) ) ) TO components.
    ENDLOOP.
    APPEND VALUE #( name = `CNT` type = cl_abap_elemdescr=>get_i( ) ) TO components.
    DATA(table) = cl_abap_tabledescr=>create( cl_abap_structdescr=>create( components ) ).
    CREATE DATA result TYPE HANDLE table.
  ENDMETHOD.


  METHOD select_part.
    " virtual properties are no columns: when only they are selected, the keys are read
    DATA(wanted) = VALUE string_table( ).
    LOOP AT names INTO DATA(selected_name).
      IF NOT line_exists( entity-fields[ name = selected_name virtual = abap_true ] ).
        APPEND selected_name TO wanted.
      ENDIF.
    ENDLOOP.
    IF names IS INITIAL.
      wanted = VALUE #( FOR f IN entity-fields WHERE ( virtual = abap_false ) ( f-name ) ).
      wanted = VALUE #( BASE wanted FOR h IN entity-hidden
                        WHERE ( of_draft = abap_true AND name <> zcl_acap_draft_model=>own_sibling ) ( h-name ) ).
    ELSEIF entity-draft-root IS NOT INITIAL AND NOT line_exists( wanted[ table_line = zcl_acap_draft_model=>uuid ] ).
      " the messages of a draft are found by it
      APPEND zcl_acap_draft_model=>uuid TO wanted.
    ENDIF.
    LOOP AT entity-keys INTO DATA(key).
      IF NOT line_exists( wanted[ table_line = key ] ).
        APPEND key TO wanted.
      ENDIF.
    ENDLOOP.
    " the ETag is made of this field, whether it is shown or not
    IF entity-etag IS NOT INITIAL AND NOT line_exists( wanted[ table_line = entity-etag ] ).
      APPEND entity-etag TO wanted.
    ENDIF.
    " and Last-Modified of this one
    IF entity-changed_at IS NOT INITIAL AND NOT line_exists( wanted[ table_line = entity-changed_at ] ).
      APPEND entity-changed_at TO wanted.
    ENDIF.
    " a field of another entity is null when there is no such entity: the column that tells
    LOOP AT entity-fields INTO DATA(field) WHERE missing IS NOT INITIAL.
      IF line_exists( wanted[ table_line = field-name ] ) AND NOT line_exists( wanted[ table_line = field-missing ] ).
        APPEND field-missing TO wanted.
      ENDIF.
    ENDLOOP.
    result = concat_lines_of( table = wanted sep = `, ` ).
  ENDMETHOD.

ENDCLASS.
