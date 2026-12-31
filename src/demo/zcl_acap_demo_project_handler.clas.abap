CLASS zcl_acap_demo_project_handler DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_acap_handler.

    CONSTANTS:
      BEGIN OF status,
        new    TYPE c LENGTH 1 VALUE 'N',
        review TYPE c LENGTH 1 VALUE 'R',
      END OF status.
    "! A budget above this needs a review
    CONSTANTS review_limit TYPE i VALUE 100000.

    "! The rules, apart from HTTP so a unit test can call them.
    "! row is the project as it will be written (on PATCH: the stored row with the changes laid over it),
    "! old is the stored row (not used on create).
    CLASS-METHODS apply
      IMPORTING create TYPE abap_bool
                old    TYPE zr_acapdemoproject OPTIONAL
      CHANGING  row    TYPE zr_acapdemoproject
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_demo_project_handler IMPLEMENTATION.

  METHOD zif_acap_handler~handle.
    " a before handler for create and update: data is the row about to be written
    FIELD-SYMBOLS <row> TYPE zr_acapdemoproject.
    FIELD-SYMBOLS <old> TYPE zr_acapdemoproject.
    ASSIGN context->data->* TO <row>.
    DATA(was_review) = abap_false.
    IF context->event = zif_acap_handler=>event-create.
      apply( EXPORTING create = abap_true CHANGING row = <row> ).
    ELSE.
      ASSIGN context->old->* TO <old>.
      was_review = xsdbool( <old>-status = status-review ).
      apply( EXPORTING create = abap_false old = <old> CHANGING row = <row> ).
    ENDIF.
    " not an error: the write goes through and the client shows the warning (header sap-messages)
    IF <row>-status = status-review AND was_review = abap_false.
      context->message( severity = zcl_acap_messages=>severity-warning
                        text     = |The budget is above { review_limit }: the project needs a review|
                        target   = `budget` ).
    ENDIF.
  ENDMETHOD.


  METHOD apply.
    " 1. Validations that look at several fields. A single missing field is the job of @required.
    IF row-budget < 0.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The budget cannot be negative` target = `budget` ).
    ENDIF.
    IF row-startDate IS NOT INITIAL AND row-endDate IS NOT INITIAL AND row-endDate < row-startDate.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The end date is before the start date` target = `endDate` ).
    ENDIF.

    " 2. A derived field that follows its inputs: always the same answer for the same dates, so it is
    "    simply worked out again on every create and every PATCH
    IF row-startDate IS NOT INITIAL AND row-endDate IS NOT INITIAL.
      row-durationDays = row-endDate - row-startDate.
    ELSE.
      row-durationDays = 0.
    ENDIF.

    " 3. A field set by a rule: new on create; a high budget sends the project to review, but only
    "    when this PATCH is the one that changes the budget, so a later reset of the status by an
    "    approver is not undone by an unrelated PATCH
    IF create = abap_true.
      row-status = status-new.
    ENDIF.
    IF row-budget > review_limit AND ( create = abap_true OR row-budget <> old-budget ).
      row-status = status-review.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
