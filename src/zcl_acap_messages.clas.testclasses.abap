*"* use this source file for your ABAP unit test classes
CLASS ltc_messages DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS header FOR TESTING.
    METHODS one_error FOR TESTING.
    METHODS many_errors FOR TESTING.
ENDCLASS.


CLASS ltc_messages IMPLEMENTATION.

  METHOD header.
    DATA(messages) = NEW zcl_acap_messages( ).
    cl_abap_unit_assert=>assert_initial( messages->header_value( ) ).
    messages->add( severity = zcl_acap_messages=>severity-warning text = `Check "this"` target = `budget` code = `W1` ).
    messages->add( severity = zcl_acap_messages=>severity-success text = `Done` ).
    messages->add( severity = 9 text = `ignored: not a severity` ).
    cl_abap_unit_assert=>assert_false( messages->has_error( ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `[{"code":"W1","message":"Check \"this\"","numericSeverity":3,"target":"budget"},`
         && `{"code":"","message":"Done","numericSeverity":1,"target":""}]`
      act = messages->header_value( ) ).
  ENDMETHOD.


  METHOD one_error.
    DATA(messages) = NEW zcl_acap_messages( ).
    messages->add( severity = zcl_acap_messages=>severity-error text = `Bad` target = `endDate` ).
    cl_abap_unit_assert=>assert_true( messages->has_error( ) ).
    DATA(error) = messages->error( ).
    cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
    cl_abap_unit_assert=>assert_equals( exp = `endDate` act = error->target ).
    " an error is not in the header: it is the answer
    cl_abap_unit_assert=>assert_initial( messages->header_value( ) ).
  ENDMETHOD.


  METHOD many_errors.
    DATA(messages) = NEW zcl_acap_messages( ).
    messages->add( severity = zcl_acap_messages=>severity-error text = `A` target = `a` ).
    messages->add( severity = zcl_acap_messages=>severity-warning text = `W` ).
    messages->add( severity = zcl_acap_messages=>severity-error text = `B` target = `b` code = `X` ).
    DATA(error) = messages->error( ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( error->details ) ).
    cl_abap_unit_assert=>assert_equals( exp = `X` act = error->details[ 2 ]-code ).
    cl_abap_unit_assert=>assert_equals( exp = `b` act = error->details[ 2 ]-target ).
  ENDMETHOD.

ENDCLASS.
