"! The background operation of one queued request. It runs as the user who sent the request, so
"! authorization checks are those of that user.
CLASS zcl_acap_async_job DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES if_bgmc_op_single_tx_uncontr.

    METHODS constructor
      IMPORTING id TYPE string.

    "! Runs a queued job: a new instance of the service (its constructor without parameters) does the request
    CLASS-METHODS run
      IMPORTING id    TYPE string
                store TYPE REF TO zif_acap_async_store.

  PRIVATE SECTION.
    DATA id TYPE string.

    CLASS-METHODS failed
      IMPORTING status        TYPE i
                code          TYPE string
                message       TYPE string
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply.
ENDCLASS.



CLASS zcl_acap_async_job IMPLEMENTATION.

  METHOD constructor.
    me->id = id.
  ENDMETHOD.


  METHOD if_bgmc_op_single_tx_uncontr~execute.
    run( id = id store = NEW zcl_acap_async_store( ) ).
  ENDMETHOD.


  METHOD failed.
    result = VALUE #( status  = status
                      headers = VALUE #( ( name = `content-type` value = `application/json; charset=utf-8` ) )
                      body    = |\{"error":\{"code":"{ code }","message":"{ escape( val = message format = cl_abap_format=>e_json_string ) }",|
                             && |"target":"","details":[]\}\}| ).
  ENDMETHOD.


  METHOD run.
    DATA(job) = store->read( id ).
    " removed by DELETE on the monitor
    IF job-id IS INITIAL.
      RETURN.
    ENDIF.
    " a unit that is started again after it failed: the action is not repeated. A job that was left running
    " gets the failure as its result; a result that is there already is kept
    IF job-state <> zif_acap_async_store=>state-queued.
      store->finish( id    = id
                     reply = COND #( WHEN job-state = zif_acap_async_store=>state-done THEN job-reply
                                     ELSE failed( status = 500 code = `INTERNAL_ERROR`
                                                  message = `The background process failed` ) ) ).
      RETURN.
    ENDIF.
    store->begin( id ).

    DATA reply TYPE zif_acap_exec=>ty_reply.
    TRY.
        DATA service TYPE REF TO zcl_acap_service.
        CREATE OBJECT service TYPE (job-service_class).
        DATA(request) = NEW zcl_axp_request( NEW zcl_axp_adapter_fake( method  = job-call-method
                                                                       path    = job-call-base_url && job-call-path
                                                                       query   = job-call-query
                                                                       headers = CORRESPONDING #( job-call-headers )
                                                                       body    = job-call-body ) ).
        reply = service->zif_acap_exec~execute( call = job-call request = request ).
      CATCH zcx_axp_http_error INTO DATA(refused).
        reply = failed( status = refused->status code = refused->code message = refused->message ).
      CATCH cx_root INTO DATA(error).
        reply = failed( status = 500 code = `INTERNAL_ERROR` message = error->get_text( ) ).
    ENDTRY.

    IF reply-status >= 400.
      store->rollback( ).
    ENDIF.
    store->finish( id = id reply = reply ).
  ENDMETHOD.

ENDCLASS.
