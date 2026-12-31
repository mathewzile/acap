CLASS zcl_acap_messages DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! The numeric severities of the sap-messages header (the Fiori convention)
    CONSTANTS:
      BEGIN OF severity,
        success TYPE i VALUE 1,
        info    TYPE i VALUE 2,
        warning TYPE i VALUE 3,
        error   TYPE i VALUE 4,
      END OF severity.

    TYPES:
      BEGIN OF ty_message,
        severity TYPE i,
        text     TYPE string,
        "! Property the message is about (OData name, such as endDate); empty for the whole request
        target   TYPE string,
        code     TYPE string,
      END OF ty_message,
      ty_messages TYPE STANDARD TABLE OF ty_message WITH EMPTY KEY.

    DATA all TYPE ty_messages READ-ONLY.

    METHODS add
      IMPORTING severity TYPE i
                text     TYPE string
                target   TYPE string OPTIONAL
                code     TYPE string OPTIONAL.
    METHODS has_error RETURNING VALUE(result) TYPE abap_bool.
    "! The messages that are no errors, as the JSON of the sap-messages header; empty if there are none
    METHODS header_value RETURNING VALUE(result) TYPE string.
    "! An error message of the request as the HTTP error a handler would raise: one message gives its text and
    "! target, several give a list in details
    METHODS error RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_messages IMPLEMENTATION.

  METHOD add.
    IF severity < zcl_acap_messages=>severity-success OR severity > zcl_acap_messages=>severity-error.
      RETURN.
    ENDIF.
    APPEND VALUE #( severity = severity text = text target = target code = code ) TO all.
  ENDMETHOD.


  METHOD has_error.
    result = xsdbool( line_exists( all[ severity = severity-error ] ) ).
  ENDMETHOD.


  METHOD header_value.
    DATA(items) = ``.
    LOOP AT all INTO DATA(message) WHERE severity <> severity-error.
      items = items && COND string( WHEN items IS NOT INITIAL THEN `,` )
           && |\{"code":"{ escape( val = message-code format = cl_abap_format=>e_json_string ) }",|
           && |"message":"{ escape( val = message-text format = cl_abap_format=>e_json_string ) }",|
           && |"numericSeverity":{ message-severity },|
           && |"target":"{ escape( val = message-target format = cl_abap_format=>e_json_string ) }"\}|.
    ENDLOOP.
    IF items IS NOT INITIAL.
      result = |[{ items }]|.
    ENDIF.
  ENDMETHOD.


  METHOD error.
    DATA(errors) = VALUE ty_messages( FOR m IN all WHERE ( severity = severity-error ) ( m ) ).
    IF lines( errors ) = 1.
      result = zcx_axp_http_error=>bad_request( message = errors[ 1 ]-text target = errors[ 1 ]-target ).
    ELSEIF lines( errors ) > 1.
      result = NEW zcx_axp_http_error( status  = 400
                                       code    = `BAD_REQUEST`
                                       message = |{ lines( errors ) } errors|
                                       details = VALUE #( FOR e IN errors
                                                          ( code = COND #( WHEN e-code IS NOT INITIAL THEN e-code ELSE `BAD_REQUEST` )
                                                            message = e-text
                                                            target  = e-target ) ) ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
