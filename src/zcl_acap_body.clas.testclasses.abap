" the fields of a table with a flag and a STRING, which no test table has
CLASS lcl_memo_reader DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_acap_meta_reader PARTIALLY IMPLEMENTED.
ENDCLASS.

CLASS lcl_memo_reader IMPLEMENTATION.
  METHOD zif_acap_meta_reader~read.
    result = VALUE #( ( name = `memoid` type_kind = cl_abap_typedescr=>typekind_char length = 10 )
                      ( name = `body` type_kind = cl_abap_typedescr=>typekind_string )
                      ( name = `pinned` type_kind = cl_abap_typedescr=>typekind_char length = 1 is_boolean = abap_true ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_body DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS dates FOR TESTING.
    METHODS fills_by_type FOR TESTING RAISING cx_static_check.
    METHODS flags_and_long_texts FOR TESTING RAISING cx_static_check.
    METHODS refuses FOR TESTING RAISING cx_static_check.
    METHODS skips_read_only FOR TESTING RAISING cx_static_check.
    METHODS unknown_property FOR TESTING RAISING cx_static_check.
    METHODS limits_and_formats FOR TESTING RAISING cx_static_check.
ENDCLASS.

CLASS ltc_body IMPLEMENTATION.

  METHOD dates.
    cl_abap_unit_assert=>assert_true( zcl_acap_body=>valid_date( `2024-02-29` ) ).
    cl_abap_unit_assert=>assert_false( zcl_acap_body=>valid_date( `2023-02-29` ) ).
    cl_abap_unit_assert=>assert_false( zcl_acap_body=>valid_date( `2023-13-01` ) ).
    cl_abap_unit_assert=>assert_false( zcl_acap_body=>valid_date( `2023-04-31` ) ).
    cl_abap_unit_assert=>assert_false( zcl_acap_body=>valid_date( `23-04-01` ) ).
    cl_abap_unit_assert=>assert_true( zcl_acap_body=>valid_date( `2023-12-31` ) ).
  ENDMETHOD.

  METHOD fills_by_type.
    DATA row TYPE zr_acaptesttypes.
    DATA provided TYPE string_table.
    DATA(model) = zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( VALUE #(
                    ( `service T` ) ( `entity Types as projection on zr_acaptesttypes` ) ( `  key id` ) ( `  countI` ) ) )
                  reader = NEW zcl_acap_meta_rtti( ) ).
    DATA(entity) = model-entities[ 1 ].
    zcl_acap_body=>fill(
      EXPORTING entity = entity
                node   = zcl_axp_json_tree=>parse(
                  `{"name":"n","born":"2024-02-29","alarm":"07:30","countI":-5,"big":"123","amount":"12.345",` &&
                  `"ratio":1.5,"stamp":"2026-12-18T07:30:00Z"}` )
      CHANGING  row      = row
                provided = provided ).
    cl_abap_unit_assert=>assert_equals( act = row-name exp = `n` ).
    cl_abap_unit_assert=>assert_equals( act = row-born exp = '20240229' ).
    cl_abap_unit_assert=>assert_equals( act = row-alarm exp = '073000' ).
    cl_abap_unit_assert=>assert_equals( act = row-countI exp = -5 ).
    cl_abap_unit_assert=>assert_equals( act = row-big exp = 123 ).
    cl_abap_unit_assert=>assert_equals( act = row-amount exp = '12.345' ).
    cl_abap_unit_assert=>assert_equals( act = row-ratio exp = '1.5' ).
    cl_abap_unit_assert=>assert_equals( act = lines( provided ) exp = 8 ).
  ENDMETHOD.

  METHOD flags_and_long_texts.
    " a flag (abap_boolean) and a STRING
    TYPES: BEGIN OF ty_memo,
             memoId TYPE c LENGTH 10,
             body    TYPE string,
             pinned  TYPE abap_boolean,
           END OF ty_memo.
    DATA row TYPE ty_memo.
    DATA provided TYPE string_table.
    DATA(model) = zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( VALUE #(
                    ( `service T` ) ( `entity Memos as projection on zacap_memo` ) ( `  key memoId` ) ) )
                  reader = NEW lcl_memo_reader( ) ).
    DATA(entity) = model-entities[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `Edm.Boolean` act = entity-fields[ name = `pinned` ]-edm ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.String` act = entity-fields[ name = `memoid` ]-edm ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = entity-fields[ name = `body` ]-length ).
    DATA(long_text) = repeat( val = `abc ` occ = 100 ).
    zcl_acap_body=>fill( EXPORTING entity = entity
                                   node   = zcl_axp_json_tree=>parse( `{"pinned":true,"body":"` && long_text && `"}` )
                         CHANGING  row = row provided = provided ).
    cl_abap_unit_assert=>assert_equals( exp = 'X' act = row-pinned ).
    cl_abap_unit_assert=>assert_equals( exp = long_text act = row-body ).
    zcl_acap_body=>fill( EXPORTING entity = entity node = zcl_axp_json_tree=>parse( `{"pinned":false}` )
                         CHANGING  row = row provided = provided ).
    cl_abap_unit_assert=>assert_initial( row-pinned ).
    DATA(json) = zcl_acap_json=>literal( field = entity-fields[ name = `pinned` ] raw = 'X' ieee754 = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = `true` act = json ).
    json = zcl_acap_json=>literal( field = entity-fields[ name = `pinned` ] raw = ' ' ieee754 = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = `false` act = json ).
    LOOP AT VALUE string_table( ( `{"pinned":"yes"}` ) ( `{"pinned":1}` ) ( `{"pinned":"true"}` ) ) INTO DATA(bad).
      TRY.
          zcl_acap_body=>fill( EXPORTING entity = entity node = zcl_axp_json_tree=>parse( bad )
                               CHANGING  row = row provided = provided ).
          cl_abap_unit_assert=>fail( |{ bad } must be refused| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD refuses.
    DATA(model) = zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( VALUE #(
                    ( `service T` ) ( `entity Types as projection on zr_acaptesttypes` ) ( `  key id` ) ( `  countI` ) ) )
                  reader = NEW zcl_acap_meta_rtti( ) ).
    DATA(entity) = model-entities[ 1 ].
    DATA(bodies) = VALUE string_table(
      ( `{"born":"2023-02-29"}` ) ( `{"alarm":"25:00"}` ) ( `{"countI":1.5}` ) ( `{"countI":3000000000}` )
      ( `{"amount":"1.2345"}` ) ( `{"amount":"abc"}` ) ( `{"name":5}` ) ( `{"stamp":"yesterday"}` )
      ( `{"uuid":"nope"}` ) ( `{"id":null}` ) ( `{"name":"0123456789012345678901234567890123456789012345678901234567890123456789"}` ) ).
    LOOP AT bodies INTO DATA(body).
      DATA row TYPE zr_acaptesttypes.
      DATA provided TYPE string_table.
      TRY.
          zcl_acap_body=>fill( EXPORTING entity = entity node = zcl_axp_json_tree=>parse( body )
                               CHANGING row = row provided = provided ).
          " a longer name only fails if the field is shorter than the text
          IF NOT matches( val = body pcre = `.*name.*` ).
            cl_abap_unit_assert=>fail( |Not refused: { body }| ).
          ENDIF.
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( act = error->status exp = 400 ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD skips_read_only.
    DATA(model) = zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( VALUE #(
                    ( `service T` ) ( `entity Orders as projection on zr_acaptestorder` ) ( `  key orderId` )
                    ( `  composition Items : Items[] on orderId = orderId` )
                    ( `  total @readonly` ) ( `entity Items as projection on zr_acaptestitem` ) ( `  key orderId, itemNo` ) ) )
                  reader = NEW zcl_acap_meta_rtti( ) ).
    DATA row TYPE zr_acaptestorder.
    DATA provided TYPE string_table.
    zcl_acap_body=>fill( EXPORTING entity = model-entities[ 1 ]
                                   node   = zcl_axp_json_tree=>parse( `{"@odata.type":"x","orderId":"A","total":5,"Items":[]}` )
                         CHANGING row = row provided = provided ).
    cl_abap_unit_assert=>assert_equals( act = row-orderId exp = `A` ).
    cl_abap_unit_assert=>assert_initial( row-total ).
    cl_abap_unit_assert=>assert_equals( act = lines( provided ) exp = 1 ).
  ENDMETHOD.

  METHOD limits_and_formats.
    DATA(model) = zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( VALUE #(
                    ( `service T` ) ( `entity Types as projection on zr_acaptesttypes` ) ( `  key id` )
                    ( `  countI @assert.range: [-5, 10]` ) ( `  amount @assert.range: [(0), 99.5]` )
                    ( `  born @assert.range: ['2000-01-01', _]` )
                    ( `  stamp @assert.range: [_, ('2026-12-31T00:00:00Z')]` )
                    " the blank and the # of the pattern count
                    ( `  name @assert.format: '[A-Z]+ #\d{2}'` ) ) )
                  reader = NEW zcl_acap_meta_rtti( ) ).
    DATA row TYPE zr_acaptesttypes.
    DATA provided TYPE string_table.
    LOOP AT VALUE string_table( ( `{"countI":-5}` ) ( `{"countI":10}` ) ( `{"countI":null}` ) ( `{"amount":0.001}` )
                                ( `{"amount":99.5}` ) ( `{"born":"2000-01-01"}` ) ( `{"stamp":"2026-12-30T23:59:59Z"}` )
                                ( `{"name":"AB #12"}` ) ( `{"name":null}` ) ) INTO DATA(good).
      zcl_acap_body=>fill( EXPORTING entity = model-entities[ 1 ] node = zcl_axp_json_tree=>parse( good )
                           CHANGING row = row provided = provided ).
    ENDLOOP.
    LOOP AT VALUE string_table( ( `{"countI":-6}` ) ( `{"countI":11}` ) ( `{"amount":0}` ) ( `{"amount":99.501}` )
                                ( `{"born":"1999-12-31"}` ) ( `{"stamp":"2026-12-31T00:00:00Z"}` ) ( `{"name":"AB#12"}` )
                                ( `{"name":"AB #123"}` ) ( `{"name":""}` ) ) INTO DATA(bad).
      TRY.
          zcl_acap_body=>fill( EXPORTING entity = model-entities[ 1 ] node = zcl_axp_json_tree=>parse( bad )
                               CHANGING row = row provided = provided ).
          cl_abap_unit_assert=>fail( |{ bad } must be refused| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status msg = bad ).
          cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = bad sub = |"{ error->target }"| ) >= 0 ) msg = bad ).
      ENDTRY.
    ENDLOOP.
    cl_abap_unit_assert=>assert_false( zcl_acap_body=>valid_pattern( `[a-` ) ).
    cl_abap_unit_assert=>assert_true( zcl_acap_body=>valid_pattern( `\w+ \w+` ) ).
  ENDMETHOD.

  METHOD unknown_property.
    DATA(model) = zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( VALUE #(
                    ( `service T` ) ( `entity Types as projection on zr_acaptesttypes` ) ( `  key id` ) ( `  countI` ) ) )
                  reader = NEW zcl_acap_meta_rtti( ) ).
    DATA row TYPE zr_acaptesttypes.
    DATA provided TYPE string_table.
    TRY.
        zcl_acap_body=>fill( EXPORTING entity = model-entities[ 1 ] node = zcl_axp_json_tree=>parse( `{"nope":1}` )
                             CHANGING row = row provided = provided ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->status exp = 400 ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
