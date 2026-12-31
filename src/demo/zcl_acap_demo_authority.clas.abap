"! Demo of zif_acap_authority, for the entities that declare @auth. A real service writes one
"! AUTHORITY-CHECK OBJECT statement here for each authorization object it declares; this one only shows the
"! shape and needs no authorization object: ZACAP_TAGS grants everything but delete (ACTVT 06) when the fixed
"! field AREA is DEMO. Any other object is refused.
CLASS zcl_acap_demo_authority DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_acap_authority.
ENDCLASS.



CLASS zcl_acap_demo_authority IMPLEMENTATION.

  METHOD zif_acap_authority~check.
    CASE object.
      WHEN `ZACAP_TAGS`.
        result = xsdbool( line_exists( fields[ table_line = `AREA=DEMO` ] )
                          AND NOT line_exists( fields[ table_line = `ACTVT=06` ] ) ).
      WHEN OTHERS.
        result = abap_false.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
