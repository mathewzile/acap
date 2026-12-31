*"* use this source file for your ABAP unit test classes
CLASS ltc_project DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS create_derives FOR TESTING RAISING cx_static_check.
    METHODS review_on_budget FOR TESTING RAISING cx_static_check.
    METHODS patch_recomputes FOR TESTING RAISING cx_static_check.
    METHODS patch_keeps_status FOR TESTING RAISING cx_static_check.
    METHODS refusals FOR TESTING.
    METHODS project
      IMPORTING budget        TYPE zr_acapdemoproject-budget DEFAULT 10
      RETURNING VALUE(result) TYPE zr_acapdemoproject.
ENDCLASS.


CLASS ltc_project IMPLEMENTATION.

  METHOD project.
    result = VALUE #( projectId = `P1` name = `Alpha` startDate = '20270101' endDate = '20270131' budget = budget ).
  ENDMETHOD.


  METHOD create_derives.
    DATA(row) = project( ).
    zcl_acap_demo_project_handler=>apply( EXPORTING create = abap_true CHANGING row = row ).
    cl_abap_unit_assert=>assert_equals( exp = 30 act = row-durationDays ).
    cl_abap_unit_assert=>assert_equals( exp = `N` act = row-status ).
  ENDMETHOD.


  METHOD review_on_budget.
    DATA(row) = project( budget = 100001 ).
    zcl_acap_demo_project_handler=>apply( EXPORTING create = abap_true CHANGING row = row ).
    cl_abap_unit_assert=>assert_equals( exp = `R` act = row-status ).
    " exactly the limit is still fine
    row = project( budget = 100000 ).
    zcl_acap_demo_project_handler=>apply( EXPORTING create = abap_true CHANGING row = row ).
    cl_abap_unit_assert=>assert_equals( exp = `N` act = row-status ).
  ENDMETHOD.


  METHOD patch_recomputes.
    DATA(old) = project( ).
    old-status = `N`.
    old-durationDays = 30.
    DATA(row) = old.
    row-endDate = '20270215'.
    row-budget = 500000.
    zcl_acap_demo_project_handler=>apply( EXPORTING create = abap_false old = old CHANGING row = row ).
    cl_abap_unit_assert=>assert_equals( exp = 45 act = row-durationDays ).
    cl_abap_unit_assert=>assert_equals( exp = `R` act = row-status ).
  ENDMETHOD.


  METHOD patch_keeps_status.
    " the budget is high but this PATCH does not touch it: an approver's status stays
    DATA(old) = project( budget = 500000 ).
    old-status = `A`.
    DATA(row) = old.
    row-name = `Alpha 2`.
    zcl_acap_demo_project_handler=>apply( EXPORTING create = abap_false old = old CHANGING row = row ).
    cl_abap_unit_assert=>assert_equals( exp = `A` act = row-status ).
  ENDMETHOD.


  METHOD refusals.
    DATA(row) = project( budget = -1 ).
    TRY.
        zcl_acap_demo_project_handler=>apply( EXPORTING create = abap_true CHANGING row = row ).
        cl_abap_unit_assert=>fail( `negative budget` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
        cl_abap_unit_assert=>assert_equals( exp = `budget` act = error->target ).
    ENDTRY.
    row = project( ).
    row-endDate = '20261231'.
    TRY.
        zcl_acap_demo_project_handler=>apply( EXPORTING create = abap_true CHANGING row = row ).
        cl_abap_unit_assert=>fail( `end before start` ).
      CATCH zcx_axp_http_error INTO error.
        cl_abap_unit_assert=>assert_equals( exp = `endDate` act = error->target ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
