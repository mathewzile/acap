CLASS ltcl_condition DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    "! 0 when the preconditions hold, else the status
    METHODS status
      IMPORTING conditions    TYPE zcl_acap_condition=>ty_request
                exists        TYPE abap_bool DEFAULT abap_true
                tag           TYPE string OPTIONAL
                changed       TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE i.
    METHODS dates FOR TESTING.
    METHODS changed_field FOR TESTING.
    METHODS if_match FOR TESTING.
    METHODS if_none_match FOR TESTING.
    METHODS if_unmodified_since FOR TESTING.
ENDCLASS.


CLASS ltcl_condition IMPLEMENTATION.

  METHOD status.
    TRY.
        zcl_acap_condition=>check( conditions = conditions exists = exists tag = tag changed = changed ).
      CATCH zcx_axp_http_error INTO DATA(error).
        result = error->status.
    ENDTRY.
  ENDMETHOD.


  METHOD dates.
    cl_abap_unit_assert=>assert_equals( exp = `Sun, 06 Nov 1994 08:49:37 GMT` act = zcl_acap_condition=>http_date( `19941106084937` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Tue, 22 Dec 2026 23:59:00 GMT` act = zcl_acap_condition=>http_date( `20261222235900` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `19941106084937`
                                        act = zcl_acap_condition=>parse_date( `Sun, 06 Nov 1994 08:49:37 GMT` ) ).
    cl_abap_unit_assert=>assert_initial( zcl_acap_condition=>parse_date( `06.11.1994` ) ).
    cl_abap_unit_assert=>assert_initial( zcl_acap_condition=>http_date( `` ) ).
  ENDMETHOD.


  METHOD changed_field.
    TYPES: BEGIN OF ty_row,
             changed TYPE utclong,
           END OF ty_row.
    DATA row TYPE ty_row.
    cl_abap_unit_assert=>assert_initial( zcl_acap_condition=>changed_of( field = `CHANGED` row = row ) ).
    row-changed = CONV utclong( `2026-12-22 10:11:12.1234567` ).
    cl_abap_unit_assert=>assert_equals( exp = `20261222101112`
                                        act = zcl_acap_condition=>changed_of( field = `CHANGED` row = row ) ).
    cl_abap_unit_assert=>assert_initial( zcl_acap_condition=>changed_of( field = `` row = row ) ).
  ENDMETHOD.


  METHOD if_match.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( conditions = VALUE #( if_match = `*` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( conditions = VALUE #( if_match = `W/"1", W/"2"` ) tag = `W/"2"` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 412 act = status( conditions = VALUE #( if_match = `W/"1"` ) tag = `W/"2"` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 412 act = status( conditions = VALUE #( if_match = `W/"1"` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 412 act = status( conditions = VALUE #( if_match = `*` ) exists = abap_false ) ).
  ENDMETHOD.


  METHOD if_none_match.
    cl_abap_unit_assert=>assert_equals( exp = 412 act = status( conditions = VALUE #( if_none_match = `*` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( conditions = VALUE #( if_none_match = `*` ) exists = abap_false ) ).
    cl_abap_unit_assert=>assert_equals( exp = 412 act = status( conditions = VALUE #( if_none_match = `W/"1"` ) tag = `W/"1"` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( conditions = VALUE #( if_none_match = `W/"1"` ) tag = `W/"2"` ) ).
  ENDMETHOD.


  METHOD if_unmodified_since.
    DATA(since) = VALUE zcl_acap_condition=>ty_request( if_unmodified_since = `Tue, 22 Dec 2026 10:00:00 GMT` ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( conditions = since changed = `20261222100000` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 412 act = status( conditions = since changed = `20261222100001` ) ).
    " no date of change, or a header that is no date: nothing to check
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( conditions = since ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( conditions = VALUE #( if_unmodified_since = `yesterday` )
                                                              changed = `20261222100001` ) ).
    " If-Match wins
    since-if_match = `*`.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( conditions = since changed = `20261222100001` ) ).
  ENDMETHOD.

ENDCLASS.
