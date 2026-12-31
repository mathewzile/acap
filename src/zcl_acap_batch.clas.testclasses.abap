CLASS lcl_exec DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_acap_exec.
    DATA calls TYPE STANDARD TABLE OF zif_acap_exec=>ty_call WITH EMPTY KEY.
ENDCLASS.

CLASS lcl_exec IMPLEMENTATION.
  METHOD zif_acap_exec~execute.
    APPEND call TO calls.
    IF call-path = `/Missing`.
      RAISE EXCEPTION zcx_axp_http_error=>not_found( message = `nothing here` ).
    ENDIF.
    result = VALUE #( status  = 200
                      headers = VALUE #( ( name = `content-type` value = `application/json` )
                                         ( LINES OF COND #( WHEN call-method = `POST`
                                                            THEN VALUE zif_acap_exec=>ty_headers(
                                                                   ( name = `location` value = `/odata/Orders('N1')` ) ) ) ) )
                      body    = |\{"path":"{ call-path }","query":"{ call-query }"\}| ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_batch DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    DATA exec TYPE REF TO lcl_exec.
    METHODS run
      IMPORTING body          TYPE string
                prefer        TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE zcl_acap_batch=>ty_result
      RAISING   zcx_axp_http_error.
    METHODS get_part
      IMPORTING url           TYPE string
                id            TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string.
    METHODS reads_in_order FOR TESTING RAISING cx_static_check.
    METHODS failed_read_goes_on FOR TESTING RAISING cx_static_check.
    METHODS urls FOR TESTING RAISING cx_static_check.
    METHODS content_id_is_echoed FOR TESTING RAISING cx_static_check.
    METHODS crlf_and_ui5_style FOR TESTING RAISING cx_static_check.
    METHODS content_id_reference FOR TESTING RAISING cx_static_check.
    METHODS bad_batches FOR TESTING RAISING cx_static_check.
    METHODS run_json
      IMPORTING requests      TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS json_batch FOR TESTING RAISING cx_static_check.
    METHODS json_failures FOR TESTING RAISING cx_static_check.
    METHODS full_answer_stops FOR TESTING RAISING cx_static_check.
ENDCLASS.

CLASS ltc_batch IMPLEMENTATION.

  METHOD run.
    exec = NEW #( ).
    result = NEW zcl_acap_batch( exec )->run( content_type = `multipart/mixed; boundary=b1`
                                              body         = body
                                              prefer       = prefer
                                              base_url     = `/odata`
                                              request      = VALUE #( ) ).
  ENDMETHOD.

  METHOD get_part.
    DATA(nl) = cl_abap_char_utilities=>newline.
    result = `--b1` && nl && `Content-Type: application/http` && nl && `Content-Transfer-Encoding: binary` && nl
          && COND string( WHEN id IS NOT INITIAL THEN `Content-ID: ` && id && nl ) && nl
          && `GET ` && url && ` HTTP/1.1` && nl && `Accept: application/json` && nl && nl && nl.
  ENDMETHOD.

  METHOD reads_in_order.
    DATA(result) = run( get_part( `Orders?$top=1` ) && get_part( `Items` ) && `--b1--` ).
    cl_abap_unit_assert=>assert_equals( act = lines( exec->calls ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 1 ]-path exp = `/Orders` ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 1 ]-query exp = `$top=1` ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 2 ]-path exp = `/Items` ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = result-content_type sub = `multipart/mixed; boundary=b_` ) = 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( count( val = result-body sub = `HTTP/1.1 200 OK` ) = 2 ) ).
  ENDMETHOD.

  METHOD failed_read_goes_on.
    DATA(result) = run( get_part( `Missing` ) && get_part( `Items` ) && `--b1--` ).
    cl_abap_unit_assert=>assert_equals( act = lines( exec->calls ) exp = 2 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = result-body sub = `HTTP/1.1 404 Not Found` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = result-body sub = `HTTP/1.1 200 OK` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = result-body sub = `"@Common.numericSeverity":4` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_equals( act = result-applied exp = `` ).
    run( body = get_part( `Items` ) && `--b1--` prefer = `odata.continue-on-error` ).
    DATA(applied) = run( body = get_part( `Items` ) && `--b1--` prefer = `return=minimal, odata.continue-on-error` )-applied.
    cl_abap_unit_assert=>assert_equals( act = applied exp = `odata.continue-on-error` ).
  ENDMETHOD.

  METHOD urls.
    run( get_part( `/odata/Orders('A')` ) && get_part( `https://host:44301/sap/odata/Orders?$count=true` ) && `--b1--` ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 1 ]-path exp = `/Orders('A')` ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 1 ]-base_url exp = `/odata` ).
  ENDMETHOD.

  METHOD content_id_is_echoed.
    DATA(result) = run( get_part( url = `Items` id = `7` ) && `--b1--` ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = result-body sub = `Content-ID: 7` ) >= 0 ) ).
  ENDMETHOD.

  METHOD crlf_and_ui5_style.
    " no space after the colon, CRLF line ends, the change set boundary after the body without a blank line
    DATA(crlf) = cl_abap_char_utilities=>cr_lf.
    DATA(body) = `--b1` && crlf && `Content-Type:application/http` && crlf && `Content-ID:3` && crlf && crlf
              && `GET Orders?sap-client=100 HTTP/1.1` && crlf && `Accept:application/json` && crlf && crlf && `--b1--`.
    DATA(result) = run( body ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 1 ]-path exp = `/Orders` ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 1 ]-headers[ name = `accept` ]-value exp = `application/json` ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = result-body sub = `Content-ID: 3` ) >= 0 ) ).
  ENDMETHOD.

  METHOD content_id_reference.
    DATA(nl) = cl_abap_char_utilities=>newline.
    DATA(post) = `--b1` && nl && `Content-Type: application/http` && nl && `Content-ID: 1` && nl && nl
              && `POST Orders HTTP/1.1` && nl && `Content-Type: application/json` && nl && nl && `{}` && nl.
    DATA(result) = run( post && get_part( `$1/Items?$top=1` ) && get_part( `$1` ) && `--b1--` ).
    cl_abap_unit_assert=>assert_equals( act = lines( exec->calls ) exp = 3 ).
    " the fake answers a POST with Location /odata/Orders('N1')
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 2 ]-path exp = `/Orders('N1')/Items` ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 2 ]-query exp = `$top=1` ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 3 ]-path exp = `/Orders('N1')` ).
    cl_abap_unit_assert=>assert_equals( act = count( val = result-body sub = `HTTP/1.1 200 OK` ) exp = 3 ).
    " system names stay what they are
    run( get_part( `$metadata` ) && `--b1--` ).
    cl_abap_unit_assert=>assert_equals( act = exec->calls[ 1 ]-path exp = `/$metadata` ).
  ENDMETHOD.

  METHOD run_json.
    exec = NEW #( ).
    DATA(answer) = NEW zcl_acap_batch( exec )->run( content_type = `application/json;IEEE754Compatible=true`
                                                    body = |\{"requests":[{ requests }]\}| prefer = `` base_url = `/odata` request = VALUE #( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `application/json` act = answer-content_type ).
    zcl_axp_json_tree=>parse( answer-body ).
    result = answer-body.
  ENDMETHOD.

  METHOD json_batch.
    DATA(body) = run_json( `{"id":"a","method":"post","url":"Orders","body":{"x":1}},`
                        && `{"id":"b","method":"GET","url":"/odata/$a/Items?$top=1","dependsOn":["a"],"headers":{"Accept":"application/json"}}` ).
    cl_abap_unit_assert=>assert_equals( exp = `{"x":1}` act = exec->calls[ 1 ]-body ).
    cl_abap_unit_assert=>assert_equals( exp = `application/json` act = exec->calls[ 1 ]-headers[ name = `content-type` ]-value ).
    cl_abap_unit_assert=>assert_equals( exp = `/Orders('N1')/Items` act = exec->calls[ 2 ]-path ).
    cl_abap_unit_assert=>assert_equals( exp = `$top=1` act = exec->calls[ 2 ]-query ).
    cl_abap_unit_assert=>assert_true( xsdbool( body CS `{"responses":[{"id":"a","status":200,"headers":{"content-type":"application/json"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( body CS `"body":{"path":"/Orders('N1')/Items"` ) ).
    " bytes come as base64url, text as text
    run_json( `{"id":"a","method":"PUT","url":"Files(1)/content","headers":{"content-type":"image/png"},"body":"-_8"},`
           && `{"id":"b","method":"PUT","url":"Files(1)/name/$value","headers":{"content-type":"text/plain"},"body":"hi"}` ).
    cl_abap_unit_assert=>assert_equals( exp = CONV xstring( `FBFF` ) act = exec->calls[ 1 ]-bytes ).
    cl_abap_unit_assert=>assert_equals( exp = `hi` act = exec->calls[ 2 ]-body ).
  ENDMETHOD.

  METHOD json_failures.
    " what depends on a failure is not run, the rest is
    DATA(body) = run_json( `{"id":"a","method":"GET","url":"Missing"},{"id":"b","method":"GET","url":"Items","dependsOn":["a"]},`
                        && `{"id":"c","method":"GET","url":"Items","dependsOn":["b"]},{"id":"d","method":"GET","url":"Orders"}` ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( exec->calls ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = count( val = body sub = `"status":424` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( body CS `{"id":"d","status":200` ) ).
    " a group fails as a whole and every request of it has an answer
    body = run_json( `{"id":"a","atomicityGroup":"g","method":"GET","url":"Items"},{"id":"b","atomicityGroup":"g","method":"GET","url":"Missing"},`
                  && `{"id":"c","method":"GET","url":"Items","dependsOn":["g"]}` ).
    cl_abap_unit_assert=>assert_true( xsdbool( body CS `{"id":"a","atomicityGroup":"g","status":424` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( body CS `{"id":"b","atomicityGroup":"g","status":404` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( body CS `{"id":"c","status":424` ) ).
    LOOP AT VALUE string_table( ( `` ) ( `{"id":"a","url":"Items"}` )
                                ( `{"id":"a","method":"GET","url":"I"},{"id":"a","method":"GET","url":"I"}` )
                                ( `{"id":"a","method":"GET","url":"I","dependsOn":["b"]},{"id":"b","method":"GET","url":"I"}` )
                                ( `{"id":"a","atomicityGroup":"g","method":"GET","url":"I"},{"id":"b","method":"GET","url":"I"},{"id":"c","atomicityGroup":"g","method":"GET","url":"I"}` )
                                ) INTO DATA(wrong).
      TRY.
          run_json( wrong ).
          cl_abap_unit_assert=>fail( |Not refused: { wrong }| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD full_answer_stops.
    exec = NEW #( ).
    DATA(result) = NEW zcl_acap_batch( service = exec max_response = 10 )->run(
      content_type = `multipart/mixed; boundary=b1`
      body         = get_part( `Orders` ) && get_part( `Items` ) && get_part( `Orders` ) && `--b1--`
      prefer       = ``
      base_url     = `/odata`
      request      = VALUE #( ) ).
    " the first ran; the second is told why it did not, the third is not mentioned
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( exec->calls ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = count( val = result-body sub = `HTTP/1.1 200 OK` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = count( val = result-body sub = `HTTP/1.1 413` ) ).
  ENDMETHOD.

  METHOD bad_batches.
    DATA(bad) = VALUE string_table( ( `` ) ( `--b1--` ) ).
    LOOP AT bad INTO DATA(body).
      TRY.
          run( body ).
          cl_abap_unit_assert=>fail( |Not refused: { body }| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( act = error->status exp = 400 ).
      ENDTRY.
    ENDLOOP.
    DATA(nl) = cl_abap_char_utilities=>newline.
    TRY.
        run( `--b1` && nl && `Content-Type: text/plain` && nl && nl && `hi` && nl && `--b1--` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO error.
        cl_abap_unit_assert=>assert_equals( act = error->status exp = 400 ).
    ENDTRY.
    " a reference to a Content-ID nobody used is an error part, the batch goes on
    DATA(unknown) = run( get_part( `$1/Items` ) && `--b1--` ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = unknown-body sub = `HTTP/1.1 400 Bad Request` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_initial( exec->calls ).
    TRY.
        NEW zcl_acap_batch( NEW lcl_exec( ) )->run( content_type = `text/plain` body = `{}` prefer = `` base_url = `` request = VALUE #( ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO error.
        cl_abap_unit_assert=>assert_equals( act = error->status exp = 415 ).
    ENDTRY.
    TRY.
        NEW zcl_acap_batch( NEW lcl_exec( ) )->run( content_type = `multipart/mixed` body = `x` prefer = `` base_url = `` request = VALUE #( ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO error.
        cl_abap_unit_assert=>assert_equals( act = error->status exp = 400 ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
