"! The check used when a service gives none: it refuses everything
CLASS zcl_acap_authority DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_acap_authority.
ENDCLASS.



CLASS zcl_acap_authority IMPLEMENTATION.

  METHOD zif_acap_authority~check.
    " Fail closed: ABAP for Cloud Development does not allow AUTHORITY-CHECK on an object name held in a variable,
    " so ACAP cannot check an authorization object by itself. An entity with @auth is refused until the service
    " passes its own implementation of zif_acap_authority, with the AUTHORITY-CHECK statements written out.
    result = abap_false.
  ENDMETHOD.

ENDCLASS.
