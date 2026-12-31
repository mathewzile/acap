"! Raw content as a value of a JSON body: an upload goes through the same steps as any change, and ZCL_ACAP_BODY
"! takes the bytes as they are. Whoever reads it as JSON gets base64, made only then
CLASS zcl_acap_bytes DEFINITION
  PUBLIC
  FINAL
  INHERITING FROM zcl_axp_json_node
  CREATE PUBLIC .

  PUBLIC SECTION.
    DATA bytes TYPE xstring READ-ONLY.

    METHODS constructor
      IMPORTING bytes TYPE xstring.
    METHODS zif_axp_json_node~as_string REDEFINITION.

  PROTECTED SECTION.
    METHODS write REDEFINITION.

  PRIVATE SECTION.
    METHODS encode.
ENDCLASS.



CLASS zcl_acap_bytes IMPLEMENTATION.

  METHOD constructor.
    super->constructor( zif_axp_json_node=>kind-string ).
    me->bytes = bytes.
  ENDMETHOD.


  METHOD encode.
    IF value IS INITIAL.
      value = cl_web_http_utility=>encode_x_base64( bytes ).
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_json_node~as_string.
    encode( ).
    result = value.
  ENDMETHOD.


  METHOD write.
    encode( ).
    super->write( writer = writer in_object = in_object name = name ).
  ENDMETHOD.

ENDCLASS.
