INTERFACE zif_acap_service
  PUBLIC .

  "! The service declaration, one entry per line; the syntax is in the ACAP user guide
  METHODS define
    RETURNING VALUE(result) TYPE string_table.

ENDINTERFACE.
