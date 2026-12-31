*"* use this source file for your ABAP unit test classes
CLASS ltc_task DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS finish_stamps_day FOR TESTING RAISING cx_static_check.
    METHODS reopen_clears_day FOR TESTING RAISING cx_static_check.
    METHODS done_task_is_locked FOR TESTING.
    METHODS bad_values FOR TESTING.
ENDCLASS.


CLASS ltc_task IMPLEMENTATION.

  METHOD finish_stamps_day.
    DATA(old) = VALUE zr_acapdemotask( projectId = `P1` taskNo = `0001` title = `T` effort = 2 ).
    DATA(row) = old.
    row-done = `X`.
    zcl_acap_demo_task_handler=>apply( EXPORTING create = abap_false today = '20270105' old = old CHANGING row = row ).
    cl_abap_unit_assert=>assert_equals( exp = '20270105' act = row-doneOn ).
    " created as done
    row = VALUE #( projectId = `P1` taskNo = `0002` title = `T` effort = 1 done = `X` ).
    zcl_acap_demo_task_handler=>apply( EXPORTING create = abap_true today = '20270106' CHANGING row = row ).
    cl_abap_unit_assert=>assert_equals( exp = '20270106' act = row-doneOn ).
  ENDMETHOD.


  METHOD reopen_clears_day.
    DATA(old) = VALUE zr_acapdemotask( projectId = `P1` taskNo = `0001` title = `T` effort = 2 done = `X` doneOn = '20270105' ).
    DATA(row) = old.
    row-done = ``.
    zcl_acap_demo_task_handler=>apply( EXPORTING create = abap_false today = '20270110' old = old CHANGING row = row ).
    cl_abap_unit_assert=>assert_initial( row-doneOn ).
  ENDMETHOD.


  METHOD done_task_is_locked.
    DATA(old) = VALUE zr_acapdemotask( projectId = `P1` taskNo = `0001` title = `T` effort = 2 done = `X` doneOn = '20270105' ).
    DATA(row) = old.
    row-title = `changed`.
    TRY.
        zcl_acap_demo_task_handler=>apply( EXPORTING create = abap_false today = '20270110' old = old CHANGING row = row ).
        cl_abap_unit_assert=>fail( `should be refused` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 409 act = error->status ).
    ENDTRY.
  ENDMETHOD.


  METHOD bad_values.
    DATA(row) = VALUE zr_acapdemotask( title = `T` effort = -1 ).
    TRY.
        zcl_acap_demo_task_handler=>apply( EXPORTING create = abap_true today = '20270110' CHANGING row = row ).
        cl_abap_unit_assert=>fail( `negative effort` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = `effort` act = error->target ).
    ENDTRY.
    row = VALUE zr_acapdemotask( title = `T` effort = 1 done = `Y` ).
    TRY.
        zcl_acap_demo_task_handler=>apply( EXPORTING create = abap_true today = '20270110' CHANGING row = row ).
        cl_abap_unit_assert=>fail( `done = Y` ).
      CATCH zcx_axp_http_error INTO error.
        cl_abap_unit_assert=>assert_equals( exp = `done` act = error->target ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
