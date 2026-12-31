CLASS zcl_acap_demo_task_handler DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_acap_handler.

    "! The rules, apart from HTTP. today is passed in so a unit test does not depend on the clock.
    CLASS-METHODS apply
      IMPORTING create TYPE abap_bool
                today  TYPE d
                old    TYPE zr_acapdemotask OPTIONAL
      CHANGING  row    TYPE zr_acapdemotask
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_demo_task_handler IMPLEMENTATION.

  METHOD zif_acap_handler~handle.
    FIELD-SYMBOLS <row> TYPE zr_acapdemotask.
    FIELD-SYMBOLS <old> TYPE zr_acapdemotask.
    ASSIGN context->data->* TO <row>.
    DATA(today) = cl_abap_context_info=>get_system_date( ).
    DATA(was_done) = abap_false.
    IF context->event = zif_acap_handler=>event-create.
      apply( EXPORTING create = abap_true today = today CHANGING row = <row> ).
    ELSE.
      ASSIGN context->old->* TO <old>.
      was_done = xsdbool( <old>-done = 'X' ).
      apply( EXPORTING create = abap_false today = today old = <old> CHANGING row = <row> ).
    ENDIF.
    IF <row>-done = 'X' AND was_done = abap_false.
      context->message( severity = zcl_acap_messages=>severity-success text = |Task { <row>-taskNo } is finished| ).
    ENDIF.
  ENDMETHOD.


  METHOD apply.
    " validations
    IF row-effort < 0.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The effort cannot be negative` target = `effort` ).
    ENDIF.
    IF row-done <> '' AND row-done <> 'X'.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `done is X or empty` target = `done` ).
    ENDIF.
    " a task that was done stays as it is, until it is opened again with done = ''
    IF create = abap_false AND old-done = 'X' AND row-done = 'X'
        AND ( row-title <> old-title OR row-effort <> old-effort ).
      RAISE EXCEPTION zcx_axp_http_error=>conflict(
        message = `A finished task cannot be changed; set done to empty first` target = `done` ).
    ENDIF.

    " derivation from the change of one field: the day a task is finished
    IF row-done = 'X' AND ( create = abap_true OR old-done <> 'X' ).
      row-doneOn = today.
    ELSEIF row-done <> 'X'.
      CLEAR row-doneOn.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
