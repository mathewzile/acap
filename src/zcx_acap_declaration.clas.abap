CLASS zcx_acap_declaration DEFINITION
  PUBLIC
  INHERITING FROM cx_static_check
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    DATA message TYPE string READ-ONLY.
    "! The line of the declaration; 0 if there is none
    DATA line TYPE i READ-ONLY.

    METHODS constructor
      IMPORTING message  TYPE string
                line     TYPE i DEFAULT 0
                previous LIKE previous OPTIONAL.

    METHODS if_message~get_text REDEFINITION.
ENDCLASS.



CLASS zcx_acap_declaration IMPLEMENTATION.

  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    me->message = message.
    me->line = line.
  ENDMETHOD.

  METHOD if_message~get_text.
    result = COND #( WHEN line > 0 THEN |line { line }: { message }| ELSE message ).
  ENDMETHOD.

ENDCLASS.
