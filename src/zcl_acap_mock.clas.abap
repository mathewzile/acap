CLASS zcl_acap_mock DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! Puts mock rows into a table entity for the test that calls it, and nothing else: the rows live in the
    "! open transaction, ACAP never commits, and discard( ) in teardown gives the table back as it was.
    "!
    "! This is a stand-in. The ABAP SQL test double framework (cl_osql_test_environment) does not find table
    "! entities on this system ('Entity not found'). When SAP supports it, only this class changes: insert
    "! fills the double instead of the table, discard clears it, and no test needs an edit.
    "!
    "! @parameter table     | Name of the table entity, e.g. ZSHOP_ORDER
    "! @parameter data      | Rows of that table entity (a table of its line type)
    "! @parameter overwrite | Replace rows that already exist (the rollback restores them). Default: a row
    "!                        that exists is an error, so a test never silently changes live data.
    CLASS-METHODS insert
      IMPORTING table     TYPE string
                data      TYPE ANY TABLE
                overwrite TYPE abap_bool DEFAULT abap_false.

    "! Gives the mock rows back: call it in teardown
    CLASS-METHODS discard.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_acap_mock IMPLEMENTATION.

  METHOD insert.
    DATA(name) = to_upper( condense( table ) ).
    IF NOT matches( val = name pcre = `[A-Z][A-Z0-9_/]{0,29}` ).
      cl_abap_unit_assert=>fail( |ZCL_ACAP_MOCK: { table } is not a table name| ).
    ENDIF.
    IF lines( data ) = 0.
      RETURN.
    ENDIF.
    TRY.
        IF overwrite = abap_true.
          MODIFY (name) FROM TABLE @data.
        ELSE.
          INSERT (name) FROM TABLE @data.
        ENDIF.
      CATCH cx_sy_open_sql_db INTO DATA(error).
        cl_abap_unit_assert=>fail( |ZCL_ACAP_MOCK: { name } already holds one of these keys (use overwrite = abap_true to replace it): { error->get_text( ) }| ).
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_error INTO DATA(other).
        cl_abap_unit_assert=>fail( |ZCL_ACAP_MOCK: { name } cannot take these rows: { other->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.


  METHOD discard.
    ROLLBACK WORK.
  ENDMETHOD.

ENDCLASS.
