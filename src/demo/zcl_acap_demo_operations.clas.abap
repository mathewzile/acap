CLASS zcl_acap_demo_operations DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    " on handler of the actions and functions of the demo service; the event is the name of the operation
    INTERFACES zif_acap_handler.
  PROTECTED SECTION.
  PRIVATE SECTION.
    METHODS approve
      IMPORTING context TYPE REF TO zcl_acap_context
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_demo_operations IMPLEMENTATION.

  METHOD zif_acap_handler~handle.
    CASE context->event.
      WHEN `APPROVE`.
        approve( context ).

      WHEN `OPENTASKS`.
        " function bound to a project: tasks that are not done
        ASSIGN context->data->* TO FIELD-SYMBOL(<project>).
        ASSIGN COMPONENT `PROJECTID` OF STRUCTURE <project> TO FIELD-SYMBOL(<projectId>).
        SELECT COUNT(*) FROM zr_acapdemotask WHERE projectId = @<projectId> AND done = @space INTO @DATA(open).
        context->set_result( |{ open }| ).

      WHEN `DAILYBUDGET`.
        " function with a parameter: GET Projects('P1')/DailyBudget(days=10)
        ASSIGN context->data->* TO <project>.
        ASSIGN COMPONENT `BUDGET` OF STRUCTURE <project> TO FIELD-SYMBOL(<budget>).
        DATA(days) = CONV i( context->param( `days` ) ).
        IF days <= 0.
          RAISE EXCEPTION NEW zcx_axp_http_error( status = 400 code = `BAD_REQUEST` message = `days must be above 0` target = `days` ).
        ENDIF.
        DATA(daily) = CONV decfloat34( <budget> ) / days.
        context->set_result( |{ round( val = daily dec = 2 ) }| ).

      WHEN `TOTALBUDGET`.
        " unbound function
        SELECT SUM( budget ) FROM zr_acapdemoproject INTO @DATA(total).
        context->set_result( |{ total }| ).

      WHEN `PLANEFFORT`.
        " unbound action with a table as parameter and a structure as result
        TYPES: BEGIN OF planned_task,
                 title  TYPE string,
                 effort TYPE p LENGTH 9 DECIMALS 2,
               END OF planned_task,
               planned_tasks TYPE STANDARD TABLE OF planned_task WITH EMPTY KEY,
               BEGIN OF plan,
                 taskCount TYPE i,
                 effort    TYPE p LENGTH 9 DECIMALS 2,
               END OF plan.
        DATA tasks TYPE planned_tasks.
        context->param_data( EXPORTING name = `tasks` IMPORTING data = tasks ).
        context->set_result_data( VALUE plan(
          taskCount = lines( tasks )
          effort    = REDUCE #( INIT sum = CONV planned_task-effort( 0 ) FOR task IN tasks NEXT sum = sum + task-effort ) ) ).
    ENDCASE.
  ENDMETHOD.


  METHOD approve.
    ASSIGN context->data->* TO FIELD-SYMBOL(<project>).
    ASSIGN COMPONENT `PROJECTID` OF STRUCTURE <project> TO FIELD-SYMBOL(<projectId>).
    ASSIGN COMPONENT `STATUS` OF STRUCTURE <project> TO FIELD-SYMBOL(<status>).
    DATA(reason) = condense( context->param( `reason` ) ).
    IF reason IS INITIAL.
      context->message( severity = zcl_acap_messages=>severity-error text = `Give the reason of the approval` target = `reason` ).
      RETURN.
    ENDIF.
    IF <status> = `A`.
      RAISE EXCEPTION NEW zcx_axp_http_error( status = 409 code = `CONFLICT` message = `The project is approved already` ).
    ENDIF.
    " the action writes with ABAP SQL itself; the request is committed by nobody (ADR-001: the caller does)
    UPDATE zr_acapdemoproject SET status = 'A', changedAt = @( utclong_current( ) ),
                                  changedBy = @( cl_abap_context_info=>get_user_technical_name( ) )
      WHERE projectId = @<projectId>.
    context->message( severity = zcl_acap_messages=>severity-success
                      text     = |Project { <projectId> } is approved: { context->param( `reason` ) }| ).
  ENDMETHOD.

ENDCLASS.
