"! Where asynchronous requests (Prefer: respond-async) wait. A service uses ZCL_ACAP_ASYNC_STORE;
"! a test passes its own, which neither commits nor schedules anything
INTERFACE zif_acap_async_store
  PUBLIC .

  CONSTANTS:
    BEGIN OF state,
      queued  TYPE c LENGTH 1 VALUE 'Q',
      running TYPE c LENGTH 1 VALUE 'R',
      done    TYPE c LENGTH 1 VALUE 'D',
    END OF state.

  TYPES:
    BEGIN OF ty_job,
      id            TYPE string,
      owner         TYPE string,
      state         TYPE c LENGTH 1,
      "! Absolute type name of the service class
      service_class TYPE string,
      call          TYPE zif_acap_exec=>ty_call,
      reply         TYPE zif_acap_exec=>ty_reply,
      "! The monitor of the background process, as text
      process       TYPE string,
    END OF ty_job.

  "! Saves the job, schedules it and commits
  METHODS queue
    IMPORTING job TYPE ty_job
    RAISING   zcx_axp_http_error.
  "! An unknown id gives a job without id
  METHODS read
    IMPORTING id            TYPE string
    RETURNING VALUE(result) TYPE ty_job.
  "! Marks the job as running and commits, so that the monitor sees it
  METHODS begin
    IMPORTING id TYPE string.
  "! Saves the answer and commits it together with what the request wrote
  METHODS finish
    IMPORTING id    TYPE string
              reply TYPE zif_acap_exec=>ty_reply.
  METHODS remove
    IMPORTING id TYPE string.
  "! Undoes what a refused request wrote
  METHODS rollback.

ENDINTERFACE.
