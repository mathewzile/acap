CLASS ltc_mock DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS teardown.
    METHODS rows_are_there_until_discard FOR TESTING.
    METHODS overwrite_replaces FOR TESTING.
ENDCLASS.


CLASS ltc_mock IMPLEMENTATION.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

  METHOD rows_are_there_until_discard.
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    orders = VALUE #( ( orderId = `UT_MOCK` customer = `mock` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    SELECT COUNT( * ) FROM zr_acaptestorder WHERE orderId = 'UT_MOCK' INTO @DATA(inside).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = inside ).
    zcl_acap_mock=>discard( ).
    SELECT COUNT( * ) FROM zr_acaptestorder WHERE orderId = 'UT_MOCK' INTO @DATA(after).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = after ).
  ENDMETHOD.

  METHOD overwrite_replaces.
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    orders = VALUE #( ( orderId = `UT_MOCK` customer = `first` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    orders = VALUE #( ( orderId = `UT_MOCK` customer = `second` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders overwrite = abap_true ).
    SELECT SINGLE customer FROM zr_acaptestorder WHERE orderId = 'UT_MOCK' INTO @DATA(customer).
    cl_abap_unit_assert=>assert_equals( exp = `second` act = condense( customer ) ).
  ENDMETHOD.

ENDCLASS.
