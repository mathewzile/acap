*"* use this source file for your ABAP unit test classes
CLASS ltc_check DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS passes FOR TESTING.
    METHODS refuses_type FOR TESTING.
    METHODS refuses_wrong_content FOR TESTING.
    METHODS refuses_size FOR TESTING.
    "! the status of the refusal, 0 when the content passes
    METHODS status
      IMPORTING content       TYPE xstring
                type          TYPE string
                max_size      TYPE i DEFAULT 0
      RETURNING VALUE(result) TYPE i.
ENDCLASS.


CLASS ltc_check IMPLEMENTATION.

  METHOD status.
    TRY.
        zcl_acap_media=>check( content = content media_type = type max_size = max_size property = `content`
                               accept = VALUE #( ( `text/*` ) ( `application/pdf` ) ( `image/png` ) ) ).
      CATCH zcx_axp_http_error INTO DATA(error).
        result = error->status.
    ENDTRY.
  ENDMETHOD.

  METHOD passes.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( content = `255044462D312E37` type = `application/pdf` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( content = `89504E470D0A1A0A00` type = `IMAGE/PNG` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( content = `41` type = `text/plain; charset=utf-8` ) ).
    " nothing uploaded: nothing to check
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( content = `` type = `` ) ).
  ENDMETHOD.

  METHOD refuses_type.
    cl_abap_unit_assert=>assert_equals( exp = 415 act = status( content = `41` type = `application/x-msdownload` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 415 act = status( content = `41` type = `` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 415 act = status( content = `41` type = `text` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 415 act = status( content = `41` type = `text/` ) ).
  ENDMETHOD.

  METHOD refuses_wrong_content.
    " a program that says it is a picture or a document
    cl_abap_unit_assert=>assert_equals( exp = 415 act = status( content = `4D5A900003000000` type = `image/png` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 415 act = status( content = `4D5A` type = `application/pdf` ) ).
    " shorter than the signature
    cl_abap_unit_assert=>assert_equals( exp = 415 act = status( content = `25` type = `application/pdf` ) ).
  ENDMETHOD.

  METHOD refuses_size.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status( content = `4142` type = `text/plain` max_size = 2 ) ).
    cl_abap_unit_assert=>assert_equals( exp = 413 act = status( content = `414243` type = `text/plain` max_size = 2 ) ).
  ENDMETHOD.

ENDCLASS.
