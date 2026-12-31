"! The JSON body of a write, checked against the properties of the entity and moved into a
"! row of its table entity. Every value is converted by the type of its property: what does
"! not fit is a 400, never cut off or rounded.
CLASS zcl_acap_body DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! The body as a JSON object; 400 when it is missing, not JSON or not an object, 415 for another media type
    CLASS-METHODS parse
      IMPORTING content_type  TYPE string
                text          TYPE string
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.

    "! Moves the properties of the object into the row. Annotations (@odata...), compositions
    "! and read-only properties are skipped; an unknown property is a 400. provided gets the
    "! ABAP names of the fields that were set.
    CLASS-METHODS fill
      IMPORTING entity   TYPE zif_acap_model=>ty_entity
                node     TYPE REF TO zif_axp_json_node
      CHANGING  row      TYPE any
                provided TYPE string_table
      RAISING   zcx_axp_http_error.

    "! One value into one field
    CLASS-METHODS convert
      IMPORTING field  TYPE zif_acap_model=>ty_field
                node   TYPE REF TO zif_axp_json_node
      CHANGING  target TYPE any
      RAISING   zcx_axp_http_error.

    "! yyyy-mm-dd that exists in the calendar
    CLASS-METHODS valid_date
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    "! A regular expression that can be used for the format of a text
    CLASS-METHODS valid_pattern
      IMPORTING pattern       TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    "! The limits, the pattern and the enum of a field; 400 when the value does not fit
    CLASS-METHODS verify
      IMPORTING field TYPE zif_acap_model=>ty_field
                value TYPE any
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    "! The limits and the pattern of a field; 400 when the value is outside
    CLASS-METHODS check
      IMPORTING field TYPE zif_acap_model=>ty_field
                value TYPE any
      RAISING   zcx_axp_http_error.
    "! -1, 0 or 1: the value is below the limit, equal to it, above it
    CLASS-METHODS compare
      IMPORTING field         TYPE zif_acap_model=>ty_field
                value         TYPE any
                limit         TYPE string
      RETURNING VALUE(result) TYPE i.
    "! ABAP ignores blanks and # in a PCRE unless it is told not to
    CLASS-METHODS as_written
      IMPORTING pattern       TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS to_number
      IMPORTING field         TYPE zif_acap_model=>ty_field
                node          TYPE REF TO zif_axp_json_node
      RETURNING VALUE(result) TYPE decfloat34
      RAISING   zcx_axp_http_error.
    CLASS-METHODS invalid
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_body IMPLEMENTATION.

  METHOD invalid.
    result = zcx_axp_http_error=>bad_request( message = message ).
  ENDMETHOD.


  METHOD parse.
    DATA(type) = to_lower( content_type ).
    IF type IS NOT INITIAL AND find( val = type sub = `json` ) < 0.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 415
                                              code    = `UNSUPPORTED_MEDIA_TYPE`
                                              message = `The body must be application/json` ).
    ENDIF.
    IF condense( text ) = ``.
      RAISE EXCEPTION invalid( `The request has no body` ).
    ENDIF.
    result = zcl_axp_json_tree=>parse( text ).
    IF result->get_kind( ) <> zif_axp_json_node=>kind-object.
      RAISE EXCEPTION invalid( `The body must be a JSON object` ).
    ENDIF.
  ENDMETHOD.


  METHOD valid_date.
    IF NOT matches( val = text pcre = `[0-9]{4}-[0-9]{2}-[0-9]{2}` ).
      RETURN.
    ENDIF.
    DATA(digits) = replace( val = text sub = `-` with = `` occ = 0 ).
    DATA(year) = CONV i( substring( val = digits len = 4 ) ).
    DATA(month) = CONV i( substring( val = digits off = 4 len = 2 ) ).
    DATA(wanted) = CONV i( substring( val = digits off = 6 len = 2 ) ).
    IF month < 1 OR month > 12 OR year < 1 OR wanted < 1.
      RETURN.
    ENDIF.
    " the day before the first of the next month is the last day of this one
    DATA first TYPE d.
    first = substring( val = digits len = 6 ) && `01`.
    DATA following TYPE d.
    following = first + 31.
    DATA month_end TYPE d.
    month_end = substring( val = following len = 6 ) && `01`.
    month_end = month_end - 1.
    result = xsdbool( wanted <= CONV i( substring( val = month_end off = 6 len = 2 ) ) ).
  ENDMETHOD.


  METHOD as_written.
    result = |(?-x)(?:{ pattern })|.
  ENDMETHOD.


  METHOD valid_pattern.
    TRY.
        DATA(unused) = xsdbool( matches( val = `a` pcre = as_written( pattern ) ) ) ##NEEDED.
        result = abap_true.
      CATCH cx_sy_regex cx_sy_regex_too_complex.
        result = abap_false.
    ENDTRY.
  ENDMETHOD.


  METHOD compare.
    CASE field-edm.
      WHEN `Edm.Date`.
        DATA day TYPE d.
        DATA given TYPE d.
        day = replace( val = limit sub = `-` with = `` occ = 0 ).
        given = value.
        result = COND #( WHEN given < day THEN -1 WHEN given > day THEN 1 ).
      WHEN `Edm.DateTimeOffset`.
        DATA(text) = |{ substring( val = limit len = 10 ) } { substring( val = limit off = 11 len = 8 ) }.0000000|.
        DATA(moment) = CONV utclong( text ).
        DATA stamp TYPE utclong.
        stamp = value.
        result = COND #( WHEN stamp < moment THEN -1 WHEN stamp > moment THEN 1 ).
      WHEN OTHERS.
        DATA(number) = CONV decfloat34( value ).
        DATA(bound) = CONV decfloat34( limit ).
        result = COND #( WHEN number < bound THEN -1 WHEN number > bound THEN 1 ).
    ENDCASE.
  ENDMETHOD.


  METHOD check.
    DATA(range) = field-range.
    IF range-low IS NOT INITIAL OR range-high IS NOT INITIAL.
      DATA(outside) = abap_false.
      DATA(rules) = VALUE string_table( ).
      IF range-low IS NOT INITIAL.
        APPEND |{ COND string( WHEN range-low_exclusive = abap_true THEN `more than` ELSE `at least` ) } { range-low }| TO rules.
        DATA(sign) = compare( field = field value = value limit = range-low ).
        outside = xsdbool( sign < 0 OR ( sign = 0 AND range-low_exclusive = abap_true ) ).
      ENDIF.
      IF range-high IS NOT INITIAL.
        APPEND |{ COND string( WHEN range-high_exclusive = abap_true THEN `less than` ELSE `at most` ) } { range-high }| TO rules.
        sign = compare( field = field value = value limit = range-high ).
        outside = xsdbool( outside = abap_true OR sign > 0 OR ( sign = 0 AND range-high_exclusive = abap_true ) ).
      ENDIF.
      IF outside = abap_true.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = COND #( WHEN field-range_text IS NOT INITIAL THEN field-range_text
                            ELSE |{ field-prop } must be { concat_lines_of( table = rules sep = ` and ` ) }| )
          target  = field-prop ).
      ENDIF.
    ENDIF.

    IF field-pattern IS NOT INITIAL.
      TRY.
          DATA(fits) = xsdbool( matches( val = CONV string( value ) pcre = as_written( field-pattern ) ) ).
        CATCH cx_sy_regex cx_sy_regex_too_complex.
          fits = abap_false.
      ENDTRY.
      IF fits = abap_false.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = COND #( WHEN field-format_text IS NOT INITIAL THEN field-format_text
                            ELSE |{ field-prop } does not have the format { field-pattern }| )
          target  = field-prop ).
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD to_number.
    CASE node->get_kind( ).
      WHEN zif_axp_json_node=>kind-number.
        result = node->as_number( ).
      WHEN zif_axp_json_node=>kind-string.
        " IEEE754Compatible sends numbers of 64 bits and decimals as strings
        DATA(text) = node->as_string( ).
        IF NOT matches( val = text pcre = `-?[0-9]{1,40}(\.[0-9]{1,40})?` ).
          RAISE EXCEPTION invalid( |{ field-prop } must be a number| ).
        ENDIF.
        result = CONV decfloat34( text ).
      WHEN OTHERS.
        RAISE EXCEPTION invalid( |{ field-prop } must be a number| ).
    ENDCASE.
  ENDMETHOD.


  METHOD convert.
    DATA(kind) = node->get_kind( ).
    IF kind = zif_axp_json_node=>kind-null.
      IF field-is_key = abap_true.
        RAISE EXCEPTION invalid( |{ field-prop } is a key and cannot be null| ).
      ENDIF.
      CLEAR target.
      RETURN.
    ENDIF.

    CASE field-edm.
      WHEN `Edm.String`.
        IF kind <> zif_axp_json_node=>kind-string.
          RAISE EXCEPTION invalid( |{ field-prop } must be a string| ).
        ENDIF.
        DATA(text) = node->as_string( ).
        IF field-length > 0 AND strlen( text ) > field-length.
          RAISE EXCEPTION invalid( |{ field-prop } is longer than { field-length } characters| ).
        ENDIF.
        IF field-type_kind = cl_abap_typedescr=>typekind_num AND NOT matches( val = text pcre = `[0-9]*` ).
          RAISE EXCEPTION invalid( |{ field-prop } holds digits only| ).
        ENDIF.
        target = text.

      WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
        DATA(whole) = to_number( field = field node = node ).
        IF frac( whole ) <> 0.
          RAISE EXCEPTION invalid( |{ field-prop } must be a whole number| ).
        ENDIF.
        DATA(low) = SWITCH decfloat34( field-edm
                      WHEN `Edm.Byte`  THEN 0
                      WHEN `Edm.Int16` THEN CONV decfloat34( `-32768` )
                      WHEN `Edm.Int32` THEN CONV decfloat34( `-2147483648` )
                      ELSE CONV decfloat34( `-9223372036854775808` ) ).
        DATA(high) = SWITCH decfloat34( field-edm
                       WHEN `Edm.Byte`  THEN 255
                       WHEN `Edm.Int16` THEN 32767
                       WHEN `Edm.Int32` THEN 2147483647
                       ELSE CONV decfloat34( `9223372036854775807` ) ).
        IF whole < low OR whole > high.
          RAISE EXCEPTION invalid( |{ field-prop } is out of range| ).
        ENDIF.
        target = whole.

      WHEN `Edm.Decimal`.
        DATA(decimal) = to_number( field = field node = node ).
        IF field-decimals >= 0.
          IF frac( decimal * ipow( base = 10 exp = field-decimals ) ) <> 0.
            RAISE EXCEPTION invalid( |{ field-prop } has more than { field-decimals } decimals| ).
          ENDIF.
          IF abs( decimal ) >= ipow( base = 10 exp = field-length - field-decimals ).
            RAISE EXCEPTION invalid( |{ field-prop } has more than { field-length - field-decimals } digits before the point| ).
          ENDIF.
        ENDIF.
        target = decimal.

      WHEN `Edm.Double`.
        target = CONV f( to_number( field = field node = node ) ).

      WHEN `Edm.Boolean`.
        IF kind <> zif_axp_json_node=>kind-boolean.
          RAISE EXCEPTION invalid( |{ field-prop } must be true or false| ).
        ENDIF.
        IF node->as_boolean( ) = abap_true.
          target = 'X'.
        ELSE.
          target = ' '.
        ENDIF.

      WHEN `Edm.Date`.
        IF kind <> zif_axp_json_node=>kind-string OR NOT valid_date( node->as_string( ) ).
          RAISE EXCEPTION invalid( |{ field-prop } must be a date like 2026-12-31| ).
        ENDIF.
        target = replace( val = node->as_string( ) sub = `-` with = `` occ = 0 ).

      WHEN `Edm.TimeOfDay`.
        IF kind <> zif_axp_json_node=>kind-string
            OR NOT matches( val = node->as_string( ) pcre = `([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9](\.[0-9]{1,12})?)?` ).
          RAISE EXCEPTION invalid( |{ field-prop } must be a time like 23:59:59| ).
        ENDIF.
        DATA(time) = replace( val = substring_before( val = node->as_string( ) && `.` sub = `.` ) sub = `:` with = `` occ = 0 ).
        IF strlen( time ) = 4.
          time = time && `00`.
        ENDIF.
        target = time.

      WHEN `Edm.DateTimeOffset`.
        IF kind <> zif_axp_json_node=>kind-string.
          RAISE EXCEPTION invalid( |{ field-prop } must be a date and time like 2026-12-31T23:59:59Z| ).
        ENDIF.
        DATA(stamp) = node->as_string( ).
        IF NOT matches( val = stamp
                        pcre = `[0-9]{4}-[0-9]{2}-[0-9]{2}T([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9](\.[0-9]{1,7})?)?(Z|[+-]00:00)` )
            OR NOT valid_date( substring( val = stamp len = 10 ) ).
          RAISE EXCEPTION invalid( |{ field-prop } must be a date and time in UTC like 2026-12-31T23:59:59Z| ).
        ENDIF.
        " drop the zone (it is zero), then complete seconds and fractions
        stamp = replace( val = stamp sub = `T` with = ` ` ).
        stamp = replace( val = stamp pcre = `(Z|[+-]00:00)$` with = `` ).
        IF strlen( stamp ) = 16.
          stamp = stamp && `:00`.
        ENDIF.
        IF find( val = stamp sub = `.` ) < 0.
          stamp = stamp && `.`.
        ENDIF.
        WHILE strlen( stamp ) < 27.
          stamp = stamp && `0`.
        ENDWHILE.
        target = CONV utclong( stamp ).

      WHEN `Edm.Guid`.
        IF kind <> zif_axp_json_node=>kind-string
            OR NOT matches( val = node->as_string( )
                            pcre = `[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}` ).
          RAISE EXCEPTION invalid( |{ field-prop } must be a GUID| ).
        ENDIF.
        target = CONV xstring( to_upper( replace( val = node->as_string( ) sub = `-` with = `` occ = 0 ) ) ).

      WHEN `Edm.Binary`.
        IF kind <> zif_axp_json_node=>kind-string.
          RAISE EXCEPTION invalid( |{ field-prop } must be a base64 string| ).
        ENDIF.
        DATA(binary) = VALUE xstring( ).
        IF node IS INSTANCE OF zcl_acap_bytes.
          " an upload of the content itself
          binary = CAST zcl_acap_bytes( node )->bytes.
        ELSE.
          " OData writes base64url; the standard alphabet is taken too
          DATA(base64) = replace( val = replace( val = node->as_string( ) sub = `-` with = `+` occ = 0 )
                                  sub = `_` with = `/` occ = 0 ).
          " base64url may leave the padding out, the decoder needs it
          WHILE strlen( base64 ) MOD 4 <> 0.
            base64 = base64 && `=`.
          ENDWHILE.
          TRY.
              binary = cl_web_http_utility=>decode_x_base64( base64 ).
            CATCH cx_root.
              RAISE EXCEPTION invalid( |{ field-prop } is not valid base64| ).
          ENDTRY.
        ENDIF.
        IF field-length > 0 AND xstrlen( binary ) > field-length.
          RAISE EXCEPTION invalid( |{ field-prop } is longer than { field-length } bytes| ).
        ENDIF.
        target = binary.

      WHEN OTHERS.
        RAISE EXCEPTION invalid( |{ field-prop } of type { field-edm } cannot be written| ).
    ENDCASE.
  ENDMETHOD.


  METHOD fill.
    LOOP AT node->names( ) INTO DATA(name).
      IF name IS INITIAL.
        RAISE EXCEPTION invalid( `A property of the body has no name` ).
      ENDIF.
      IF substring( val = name len = 1 ) = `@`.
        CONTINUE.
      ENDIF.
      READ TABLE entity-fields INTO DATA(field) WITH KEY prop = name.
      IF sy-subrc <> 0.
        IF line_exists( entity-compositions[ name = name ] ).
          CONTINUE.
        ENDIF.
        " a stream can also come as base64 inside the JSON of the entity
        IF NOT line_exists( entity-streams[ prop = name ] ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ replace( val = entity-name sub = zcl_acap_draft_model=>suffix with = `` ) } has no property { name }| target = name ).
        ENDIF.
        field = entity-streams[ prop = name ].
        field-edm = `Edm.Binary`.
      ENDIF.
      IF field-read_only = abap_true.
        CONTINUE.
      ENDIF.
      ASSIGN COMPONENT field-name OF STRUCTURE row TO FIELD-SYMBOL(<target>).
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      " an error about a value names the property it is about
      TRY.
          convert( EXPORTING field = field node = node->get( name ) CHANGING target = <target> ).
        CATCH zcx_axp_http_error INTO DATA(error).
          IF error->target IS NOT INITIAL.
            RAISE EXCEPTION error.
          ENDIF.
          RAISE EXCEPTION NEW zcx_axp_http_error( status = error->status code = error->code message = error->message
                                                  target = field-prop ).
      ENDTRY.
      " only values that fit the declaration; null empties the field, which @mandatory guards
      IF ( field-range IS NOT INITIAL OR field-pattern IS NOT INITIAL OR field-values IS NOT INITIAL )
          AND node->get( name )->get_kind( ) <> zif_axp_json_node=>kind-null.
        verify( field = field value = <target> ).
      ENDIF.
      APPEND field-name TO provided.
    ENDLOOP.
  ENDMETHOD.


  METHOD verify.
    IF field-range IS NOT INITIAL OR field-pattern IS NOT INITIAL.
      check( field = field value = value ).
    ENDIF.
    IF field-values IS NOT INITIAL.
      DATA(given) = condense( |{ value }| ).
      IF NOT line_exists( field-values[ value = given ] ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = COND #( WHEN field-range_text IS NOT INITIAL THEN field-range_text
                            ELSE |{ field-prop } takes { concat_lines_of( table = VALUE string_table( FOR v IN field-values ( |'{ v-value }'| ) )
                                                                          sep   = `, ` ) }| )
          target  = field-prop ).
      ENDIF.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
