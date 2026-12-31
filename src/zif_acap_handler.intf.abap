"! A handler of a service: register it with before( ), on( ) or after( ) of the service class
INTERFACE zif_acap_handler
  PUBLIC .

  CONSTANTS:
    BEGIN OF event,
      create TYPE string VALUE `CREATE`,
      update TYPE string VALUE `UPDATE`,
      delete TYPE string VALUE `DELETE`,
      "! After phase only: rows have been read; the handler fills virtual properties (zcl_acap_context=>set_virtual)
      read   TYPE string VALUE `READ`,
      "! Drafts, as in CAP. Registered for <Entity>.drafts: a draft is created, changed or deleted. CREATE, UPDATE and
      "! DELETE (or CANCEL) mean the same there
      new     TYPE string VALUE `NEW`,
      patch   TYPE string VALUE `PATCH`,
      discard TYPE string VALUE `DISCARD`,
      "! Registered for <Entity>: a draft is made of the active entity, which is what the handler sees
      edit    TYPE string VALUE `EDIT`,
      "! Registered for <Entity>: short for CREATE and UPDATE. For <Entity>.drafts: the draft is about to become the
      "! active entity (before), or has become it (after)
      save    TYPE string VALUE `SAVE`,
    END OF event.

  CONSTANTS:
    BEGIN OF phase,
      before TYPE string VALUE `BEFORE`,
      on     TYPE string VALUE `ON`,
      after  TYPE string VALUE `AFTER`,
    END OF phase.

  TYPES:
    BEGIN OF ty_registration,
      phase   TYPE string,
      entity  TYPE string,
      event   TYPE string,
      handler TYPE REF TO zif_acap_handler,
    END OF ty_registration,
    ty_registrations TYPE STANDARD TABLE OF ty_registration WITH EMPTY KEY.

  "! Raise zcx_axp_http_error to refuse (400, 403, 409, ...): the whole request is rolled back
  METHODS handle
    IMPORTING context TYPE REF TO zcl_acap_context
    RAISING   zcx_axp_http_error.

ENDINTERFACE.
