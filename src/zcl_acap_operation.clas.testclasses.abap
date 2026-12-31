*"* use this source file for your ABAP unit test classes
CLASS ltc_operation DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS good_values FOR TESTING RAISING cx_static_check.
    METHODS bad_values FOR TESTING.
    METHODS json_values FOR TESTING RAISING cx_static_check.
    METHODS check
      IMPORTING edm       TYPE string
                text      TYPE string
                is_string TYPE abap_bool DEFAULT abap_false
      RAISING   zcx_axp_http_error.
    METHODS refused
      IMPORTING edm       TYPE string
                text      TYPE string
                is_string TYPE abap_bool DEFAULT abap_false.
ENDCLASS.


CLASS ltc_operation IMPLEMENTATION.

  METHOD check.
    zcl_acap_operation=>check_value( param = VALUE #( name = `p` edm = edm ) text = text is_string = is_string ).
  ENDMETHOD.


  METHOD refused.
    TRY.
        check( edm = edm text = text is_string = is_string ).
        cl_abap_unit_assert=>fail( |{ edm } { text } should be refused| ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
        cl_abap_unit_assert=>assert_equals( exp = `p` act = error->target ).
    ENDTRY.
  ENDMETHOD.


  METHOD good_values.
    check( edm = `Edm.String` text = `abc` is_string = abap_true ).
    check( edm = `Edm.Int32` text = `-2147483647` ).
    check( edm = `Edm.Int64` text = `9007199254740993` ).
    check( edm = `Edm.Decimal` text = `12.50` ).
    check( edm = `Edm.Decimal` text = `12.50` is_string = abap_true ).
    check( edm = `Edm.Boolean` text = `true` ).
    check( edm = `Edm.Date` text = `2028-02-29` ).
    check( edm = `Edm.Guid` text = `1b2c3d4e-0000-4000-8000-123456789abc` ).
    check( edm = `Edm.TimeOfDay` text = `23:59:59` ).
    check( edm = `Edm.DateTimeOffset` text = `2026-12-31T10:00:00Z` ).
  ENDMETHOD.


  METHOD bad_values.
    refused( edm = `Edm.String` text = `12` ).
    refused( edm = `Edm.Int32` text = `2147483648` ).
    refused( edm = `Edm.Int32` text = `1.5` ).
    refused( edm = `Edm.Int32` text = `1` is_string = abap_true ).
    refused( edm = `Edm.Decimal` text = `abc` ).
    refused( edm = `Edm.Boolean` text = `yes` ).
    refused( edm = `Edm.Boolean` text = `true` is_string = abap_true ).
    refused( edm = `Edm.Date` text = `2027-02-29` ).
    refused( edm = `Edm.Guid` text = `not-a-guid` ).
    refused( edm = `Edm.TimeOfDay` text = `25` ).
    refused( edm = `Edm.DateTimeOffset` text = `2026-12-31` ).
  ENDMETHOD.


  METHOD json_values.
    cl_abap_unit_assert=>assert_equals( exp = `12` act = zcl_acap_operation=>json_value( edm = `Edm.Int32` text = `12` ieee754 = abap_false ) ).
    cl_abap_unit_assert=>assert_equals( exp = `1.5` act = zcl_acap_operation=>json_value( edm = `Edm.Decimal` text = `1.5` ieee754 = abap_false ) ).
    cl_abap_unit_assert=>assert_equals( exp = `"1.5"` act = zcl_acap_operation=>json_value( edm = `Edm.Decimal` text = `1.5` ieee754 = abap_true ) ).
    cl_abap_unit_assert=>assert_equals( exp = `true` act = zcl_acap_operation=>json_value( edm = `Edm.Boolean` text = `true` ieee754 = abap_false ) ).
    cl_abap_unit_assert=>assert_equals( exp = `"a\"b"` act = zcl_acap_operation=>json_value( edm = `Edm.String` text = `a"b` ieee754 = abap_false ) ).
    TRY.
        zcl_acap_operation=>json_value( edm = `Edm.Int32` text = `x` ieee754 = abap_false ).
        cl_abap_unit_assert=>fail( `a handler result that is no number must fail` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 500 act = error->status ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
