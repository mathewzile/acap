"! The authorization check behind @auth and the to of @restrict. A service implements it with AUTHORITY-CHECK
"! statements written out (ABAP for Cloud Development does not allow a variable object name); the default refuses
"! everything.
INTERFACE zif_acap_authority
  PUBLIC .

  "! object: authorization object. fields: ID=VALUE for each authorization field, ACTVT included.
  "! True when the user may.
  METHODS check
    IMPORTING object        TYPE string
              fields        TYPE string_table
    RETURNING VALUE(result) TYPE abap_bool.

  "! The values of $user.NAME of the current user, for @restrict. Not implemented or empty: no row matches
  METHODS attribute DEFAULT IGNORE
    IMPORTING name          TYPE string
    RETURNING VALUE(result) TYPE string_table.

ENDINTERFACE.
