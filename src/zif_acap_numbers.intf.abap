"! The next number for a @numberrange key. A service uses ZCL_ACAP_NUMBERS; a test passes its own
INTERFACE zif_acap_numbers
  PUBLIC .

  "! The number as digits, leading zeros or not
  METHODS next
    IMPORTING object        TYPE string
              interval      TYPE string
              " of a number range object with subobjects, such as a company code
              subobject     TYPE string OPTIONAL
    RETURNING VALUE(result) TYPE string
    RAISING   zcx_axp_http_error.

ENDINTERFACE.
