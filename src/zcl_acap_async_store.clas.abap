"! Jobs in the table entity ZR_ACAPAsyncRequest, run by the background processing framework (bgPF). This is the one place
"! besides $batch where ACAP commits: the job must be saved before the answer 202 is sent.
CLASS zcl_acap_async_store DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_acap_async_store.

  PRIVATE SECTION.
    METHODS save
      IMPORTING job TYPE zif_acap_async_store=>ty_job.
ENDCLASS.



CLASS zcl_acap_async_store IMPLEMENTATION.

  METHOD save.
    DATA content TYPE xstring.
    CALL TRANSFORMATION id SOURCE job = job RESULT XML content.
    UPDATE zr_acapasyncrequest SET jobState = @job-state, content = @content WHERE jobId = @job-id.
  ENDMETHOD.


  METHOD zif_acap_async_store~queue.
    DATA content TYPE xstring.
    CALL TRANSFORMATION id SOURCE job = job RESULT XML content.
    " answers that nobody fetched go after a day or two
    DATA(yesterday) = CONV d( cl_abap_context_info=>get_system_date( ) - 1 ).
    DELETE FROM zr_acapasyncrequest WHERE createdOn < @yesterday.
    INSERT zr_acapasyncrequest FROM @( VALUE #( jobId     = job-id
                                                jobOwner  = job-owner
                                                jobState  = job-state
                                                createdOn = cl_abap_context_info=>get_system_date( )
                                                content   = content ) ).
    TRY.
        DATA(process) = cl_bgmc_process_factory=>get_default( )->create( )->set_operation_tx_uncontrolled(
          NEW zcl_acap_async_job( job-id ) )->save_for_execution( ).
        " kept so that read( ) can tell a process that failed from one that still waits. Saved in the same
        " LUW: the process cannot start before the commit
        DATA(queued) = job.
        queued-process = process->to_string( ).
        save( queued ).
        COMMIT WORK.
      CATCH cx_bgmc INTO DATA(error).
        RAISE EXCEPTION zcx_axp_http_error=>internal( message = |The request cannot be queued: { error->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_acap_async_store~read.
    SELECT SINGLE jobState, content FROM zr_acapasyncrequest WHERE jobId = @id INTO @DATA(row).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    CALL TRANSFORMATION id SOURCE XML row-content RESULT job = result.
    result-state = row-jobState.
    IF result-state = zif_acap_async_store=>state-done OR result-process IS INITIAL.
      RETURN.
    ENDIF.
    TRY.
        " a process that dumped or gave up never finishes its job: answer for it
        IF cl_bgmc_process_factory=>create_monitor_from_string( result-process )->get_state( )
            = if_bgmc_process_monitor=>gcs_state-erroneous.
          result-state = zif_acap_async_store=>state-done.
          result-reply = VALUE #(
            status  = 500
            headers = VALUE #( ( name = `content-type` value = `application/json; charset=utf-8` ) )
            body    = `{"error":{"code":"INTERNAL_SERVER_ERROR","message":"The background process failed"}}` ).
        ENDIF.
      CATCH cx_bgmc.
        " the process is gone from the monitor: the job stays as stored
        RETURN.
    ENDTRY.
  ENDMETHOD.


  METHOD zif_acap_async_store~begin.
    UPDATE zr_acapasyncrequest SET jobState = @zif_acap_async_store=>state-running WHERE jobId = @id.
    COMMIT WORK.
  ENDMETHOD.


  METHOD zif_acap_async_store~finish.
    DATA(job) = zif_acap_async_store~read( id ).
    job-state = zif_acap_async_store=>state-done.
    job-reply = reply.
    save( job ).
    COMMIT WORK.
  ENDMETHOD.


  METHOD zif_acap_async_store~remove.
    DELETE FROM zr_acapasyncrequest WHERE jobId = @id.
  ENDMETHOD.


  METHOD zif_acap_async_store~rollback.
    ROLLBACK WORK.
  ENDMETHOD.

ENDCLASS.
