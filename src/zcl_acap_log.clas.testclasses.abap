CLASS ltc_log DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS teardown.
    METHODS levels FOR TESTING.
    METHODS wanted FOR TESTING.
    METHODS switches FOR TESTING.
    METHODS timestamp_literal FOR TESTING.
ENDCLASS.


CLASS ltc_log IMPLEMENTATION.

  METHOD teardown.
    ROLLBACK WORK.
  ENDMETHOD.

  METHOD timestamp_literal.
    " a character literal of the form 2026-12-31 12:00:00.1234567 is a value for a utclong column
    DATA rows TYPE STANDARD TABLE OF zr_acaplogconfig WITH EMPTY KEY.
    rows = VALUE #( ( scope = 'USER' value = 'UT_STAMP' logLevel = 'ALL' expiresAt = CONV utclong( `2026-12-31 12:00:00.1234567` ) ) ).
    MODIFY zr_acaplogconfig FROM TABLE @rows.
    DATA(cond) = `expiresAt = '2026-12-31 12:00:00.1234567' AND value = 'UT_STAMP'`.
    SELECT COUNT( * ) FROM zr_acaplogconfig WHERE (cond) INTO @DATA(n).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = n ).
  ENDMETHOD.

  METHOD levels.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = zcl_acap_log=>level_of( `` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = zcl_acap_log=>level_of( `nonsense` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = zcl_acap_log=>level_of( `errors` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = zcl_acap_log=>level_of( ` Refusals ` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = zcl_acap_log=>level_of( `ALL` ) ).
  ENDMETHOD.

  METHOD wanted.
    cl_abap_unit_assert=>assert_false( zcl_acap_log=>is_wanted( configured = 0 status = 500 ) ).
    cl_abap_unit_assert=>assert_true( zcl_acap_log=>is_wanted( configured = 1 status = 500 ) ).
    cl_abap_unit_assert=>assert_false( zcl_acap_log=>is_wanted( configured = 1 status = 404 ) ).
    cl_abap_unit_assert=>assert_true( zcl_acap_log=>is_wanted( configured = 2 status = 404 ) ).
    cl_abap_unit_assert=>assert_false( zcl_acap_log=>is_wanted( configured = 2 status = 200 ) ).
    cl_abap_unit_assert=>assert_true( zcl_acap_log=>is_wanted( configured = 3 status = 200 ) ).
  ENDMETHOD.

  METHOD switches.
    " the switches are rows of ZR_ACAPLOGCONFIG; the highest of user and endpoint counts, an expired one does not
    DATA(log) = NEW zcl_acap_log( ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = log->configured( user = `UT_NOBODY` endpoint = `/ut_nowhere` ) ).
    DATA rows TYPE STANDARD TABLE OF zr_acaplogconfig WITH EMPTY KEY.
    rows = VALUE #( ( scope = 'USER' value = 'UT_NOBODY' logLevel = 'ERRORS' )
                    ( scope = 'ENDPOINT' value = '/ut_nowhere' logLevel = 'ALL' )
                    ( scope = 'ENDPOINT' value = '/ut_old' logLevel = 'ALL' expiresAt = utclong_add( val = utclong_current( ) days = -1 ) ) ).
    MODIFY zr_acaplogconfig FROM TABLE @rows.
    cl_abap_unit_assert=>assert_equals( exp = 1 act = log->configured( user = `UT_NOBODY` endpoint = `/other` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = log->configured( user = `UT_NOBODY` endpoint = `/ut_nowhere` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = log->configured( user = `UT_X` endpoint = `/ut_old` ) ).
  ENDMETHOD.

ENDCLASS.
