CLASS zcl_acap_json DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_value,
        "! The value as text, not escaped
        text TYPE string,
        "! S: a JSON string, N: a JSON number, 0: null
        kind TYPE c LENGTH 1,
      END OF ty_value.

    "! One field of a row in its OData form. With ieee754 set, Decimal and Int64 become strings
    CLASS-METHODS format
      IMPORTING field         TYPE zif_acap_model=>ty_field
                raw           TYPE any
                ieee754       TYPE abap_bool
      RETURNING VALUE(result) TYPE ty_value.

    "! The JSON text of one field value: "abc", 12 or null
    CLASS-METHODS literal
      IMPORTING field         TYPE zif_acap_model=>ty_field
                raw           TYPE any
                ieee754       TYPE abap_bool
      RETURNING VALUE(result) TYPE string.

    "! One entity as a JSON object with the given fields, in the order of the model.
    "! etag_field: ABAP name of the field the ETag is made of; adds @odata.etag
    CLASS-METHODS row
      IMPORTING fields        TYPE zif_acap_model=>ty_fields
                names         TYPE string_table
                data          TYPE any
                ieee754       TYPE abap_bool
                etag_field    TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string.

    "! The ETag of a row: a weak tag made of the value of the field, W/"value"
    CLASS-METHODS etag
      IMPORTING fields        TYPE zif_acap_model=>ty_fields
                etag_field    TYPE string
                data          TYPE any
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_acap_json IMPLEMENTATION.

  METHOD format.
    CASE field-edm.
      WHEN `Edm.String`.
        DATA(string) = CONV string( raw ).
        result = VALUE #( text = string kind = 'S' ).

      WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32`.
        DATA(small) = CONV int8( raw ).
        result = VALUE #( text = |{ small }| kind = 'N' ).

      WHEN `Edm.Int64`.
        DATA(big) = CONV int8( raw ).
        result = VALUE #( text = |{ big }| kind = COND #( WHEN ieee754 = abap_true THEN 'S' ELSE 'N' ) ).

      WHEN `Edm.Decimal`.
        DATA(decimal) = CONV decfloat34( raw ).
        result = VALUE #( text = |{ decimal }| kind = COND #( WHEN ieee754 = abap_true THEN 'S' ELSE 'N' ) ).

      WHEN `Edm.Double`.
        DATA(float) = CONV f( raw ).
        result = VALUE #( text = |{ float }| kind = 'N' ).

      WHEN `Edm.Date`.
        DATA(date) = CONV d( raw ).
        result = COND #( WHEN date IS INITIAL THEN VALUE #( kind = '0' )
                         ELSE VALUE #( text = |{ date DATE = ISO }| kind = 'S' ) ).

      WHEN `Edm.TimeOfDay`.
        DATA(time) = CONV t( raw ).
        result = VALUE #( text = |{ time TIME = ISO }| kind = 'S' ).

      WHEN `Edm.DateTimeOffset`.
        DATA(stamp) = CONV utclong( raw ).
        IF stamp IS INITIAL.
          result = VALUE #( kind = '0' ).
        ELSE.
          DATA(iso) = |{ stamp TIMESTAMP = ISO }|.
          iso = replace( val = iso sub = `,` with = `.` ).
          IF NOT iso CP `*Z`.
            iso = iso && `Z`.
          ENDIF.
          result = VALUE #( text = iso kind = 'S' ).
        ENDIF.

      WHEN `Edm.Boolean`.
        " only a virtual property can be one: an ABAP flag, true when it holds anything but space, 0 or ''
        DATA(flag) = CONV string( raw ).
        result = VALUE #( text = COND #( WHEN flag IS INITIAL OR flag = `0` OR flag = `-` THEN `false` ELSE `true` ) kind = 'N' ).

      WHEN `Edm.Guid`.
        DATA(guid) = to_lower( CONV string( CONV xstring( raw ) ) ).
        IF strlen( guid ) = 32.
          guid = |{ guid(8) }-{ guid+8(4) }-{ guid+12(4) }-{ guid+16(4) }-{ guid+20(12) }|.
        ENDIF.
        result = VALUE #( text = guid kind = 'S' ).

      WHEN `Edm.Binary`.
        " base64url, as OData wants it
        DATA(base64) = cl_web_http_utility=>encode_x_base64( CONV xstring( raw ) ).
        base64 = replace( val = replace( val = base64 sub = `+` with = `-` occ = 0 ) sub = `/` with = `_` occ = 0 ).
        result = VALUE #( text = base64 kind = 'S' ).

      WHEN OTHERS.
        result = VALUE #( kind = '0' ).
    ENDCASE.
  ENDMETHOD.


  METHOD literal.
    DATA(value) = format( field = field raw = raw ieee754 = ieee754 ).
    result = SWITCH #( value-kind
                       WHEN 'S' THEN |"{ escape( val = value-text format = cl_abap_format=>e_json_string ) }"|
                       WHEN 'N' THEN value-text
                       ELSE `null` ).
  ENDMETHOD.


  METHOD etag.
    READ TABLE fields INTO DATA(field) WITH KEY name = etag_field.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    ASSIGN COMPONENT etag_field OF STRUCTURE data TO FIELD-SYMBOL(<value>).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    DATA(value) = format( field = field raw = <value> ieee754 = abap_false ).
    DATA(text) = replace( val = value-text sub = `"` with = `` occ = 0 ).
    IF text IS INITIAL OR text = `null`.
      text = `0`.
    ENDIF.
    result = |W/"{ text }"|.
  ENDMETHOD.


  METHOD row.
    result = `{`.
    IF etag_field IS NOT INITIAL.
      result = result && |"@odata.etag":"{ escape( val = etag( fields = fields etag_field = etag_field data = data )
                                                   format = cl_abap_format=>e_json_string ) }",|.
    ENDIF.
    LOOP AT fields INTO DATA(field).
      IF names IS NOT INITIAL AND NOT line_exists( names[ table_line = field-name ] ).
        CONTINUE.
      ENDIF.
      ASSIGN COMPONENT field-name OF STRUCTURE data TO FIELD-SYMBOL(<value>).
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      IF result <> `{` AND substring( val = result off = strlen( result ) - 1 len = 1 ) <> `,`.
        result = result && `,`.
      ENDIF.
      IF field-missing IS NOT INITIAL AND zcl_acap_source=>is_missing( field = field row = data ) = abap_true.
        result = result && |"{ field-prop }":null|.
        CONTINUE.
      ENDIF.
      result = result && |"{ field-prop }":{ literal( field = field raw = <value> ieee754 = ieee754 ) }|.
    ENDLOOP.
    " only the ETag came out (the selection holds no column): no comma before the brace
    IF substring( val = result off = strlen( result ) - 1 len = 1 ) = `,`.
      result = substring( val = result len = strlen( result ) - 1 ).
    ENDIF.
    result = result && `}`.
  ENDMETHOD.

ENDCLASS.
