"! What an uploaded content must satisfy: @maxsize, @accept and, with @accept, that the first bytes are those
"! of the declared type. The signature check finds mislabelled files; it is no virus scan.
CLASS zcl_acap_media DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! 413 when the content is larger than max_size; 415 when the media type is not one of accept or the content
    "! does not start as that type does. Empty content passes. No accept: any type; max_size 0: no own limit
    CLASS-METHODS check
      IMPORTING content    TYPE xstring
                media_type TYPE string
                accept     TYPE string_table
                max_size   TYPE i
                property   TYPE string
      RAISING   zcx_axp_http_error.

    "! 413 when raw content is larger than the service takes at all
    CLASS-METHODS check_upload
      IMPORTING content  TYPE xstring
                max_size TYPE i
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    "! false only for a type whose signature is known and not found
    CLASS-METHODS has_signature
      IMPORTING content       TYPE xstring
                media_type    TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    CLASS-METHODS starts
      IMPORTING content       TYPE xstring
                prefix        TYPE xstring
      RETURNING VALUE(result) TYPE abap_bool.
    CLASS-METHODS refused
      IMPORTING message       TYPE string
                property      TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_media IMPLEMENTATION.

  METHOD check.
    IF content IS INITIAL.
      RETURN.
    ENDIF.
    IF max_size > 0 AND xstrlen( content ) > max_size.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 413
                                              code    = `PAYLOAD_TOO_LARGE`
                                              message = |{ property } is larger than { max_size } bytes|
                                              target  = property ).
    ENDIF.
    IF accept IS INITIAL.
      RETURN.
    ENDIF.
    " text/plain; charset=utf-8 is text/plain
    SPLIT media_type AT `;` INTO DATA(essence) DATA(parameters) ##NEEDED.
    essence = to_lower( condense( essence ) ).
    IF essence IS INITIAL.
      RAISE EXCEPTION refused( message = |Say the media type of { property }| property = property ).
    ENDIF.
    SPLIT essence AT `/` INTO DATA(main) DATA(sub).
    IF main IS INITIAL OR sub IS INITIAL OR NOT ( line_exists( accept[ table_line = essence ] )
        OR line_exists( accept[ table_line = main && `/*` ] ) OR line_exists( accept[ table_line = `*/*` ] ) ).
      RAISE EXCEPTION refused( message = |{ property } does not take { essence }; it takes { concat_lines_of( table = accept sep = `, ` ) }|
                               property = property ).
    ENDIF.
    IF has_signature( content = content media_type = essence ) = abap_false.
      RAISE EXCEPTION refused( message = |The content of { property } is not { essence }| property = property ).
    ENDIF.
  ENDMETHOD.


  METHOD check_upload.
    IF xstrlen( content ) > max_size.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 413
                                              code    = `PAYLOAD_TOO_LARGE`
                                              message = |The content is larger than { max_size } bytes| ).
    ENDIF.
  ENDMETHOD.


  METHOD refused.
    result = NEW zcx_axp_http_error( status  = 415
                                     code    = `UNSUPPORTED_MEDIA_TYPE`
                                     message = message
                                     target  = property ).
  ENDMETHOD.


  METHOD starts.
    DATA(length) = xstrlen( prefix ).
    result = xsdbool( xstrlen( content ) >= length AND content(length) = prefix ).
  ENDMETHOD.


  METHOD has_signature.
    CASE media_type.
      WHEN `application/pdf`.
        result = starts( content = content prefix = CONV #( `255044462D` ) ).
      WHEN `image/png`.
        result = starts( content = content prefix = CONV #( `89504E470D0A1A0A` ) ).
      WHEN `image/jpeg`.
        result = starts( content = content prefix = CONV #( `FFD8FF` ) ).
      WHEN `image/gif`.
        result = xsdbool( starts( content = content prefix = CONV #( `474946383761` ) ) = abap_true
                          OR starts( content = content prefix = CONV #( `474946383961` ) ) = abap_true ).
      WHEN `image/webp`.
        " RIFF, four bytes of length, WEBP
        result = xsdbool( xstrlen( content ) >= 12 AND content(4) = '52494646' AND content+8(4) = '57454250' ).
      WHEN `application/zip`
          OR `application/vnd.openxmlformats-officedocument.wordprocessingml.document`
          OR `application/vnd.openxmlformats-officedocument.spreadsheetml.sheet`
          OR `application/vnd.openxmlformats-officedocument.presentationml.presentation`.
        result = starts( content = content prefix = CONV #( `504B` ) ).
      WHEN OTHERS.
        result = abap_true.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
