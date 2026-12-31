"! Query options sent in the body of POST .../$query or of a QUERY request, as the query string of a URL
CLASS zcl_acap_query_body DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! text/plain (as in a URL), application/x-www-form-urlencoded (+ is a blank) or application/json
    "! ($filter and the like as members). 415 for another type, 400 for a bad body, 501 for JSON members
    "! that are not system query options (function parameters, @expression)
    CLASS-METHODS as_query
      IMPORTING content_type  TYPE string
                body          TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    CLASS-METHODS from_json
      IMPORTING body          TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_query_body IMPLEMENTATION.

  METHOD as_query.
    SPLIT content_type AT `;` INTO DATA(media) DATA(parameters) ##NEEDED.
    media = to_lower( condense( media ) ).
    " a line end after the last option is what many tools add
    DATA(text) = replace( val = body pcre = `[\r\n]+$` with = `` ).
    CASE media.
      WHEN `text/plain`.
        IF find( val = text pcre = `\s` ) >= 0.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `Percent-encode blanks and line ends in a text/plain query body` ).
        ENDIF.
        result = text.
      WHEN `application/x-www-form-urlencoded`.
        result = replace( val = text sub = `+` with = `%20` occ = 0 ).
      WHEN `application/json`.
        result = from_json( body ).
      WHEN OTHERS.
        RAISE EXCEPTION NEW zcx_axp_http_error(
          status  = 415
          code    = `UNSUPPORTED_MEDIA_TYPE`
          message = `Send the query options as text/plain, application/x-www-form-urlencoded or application/json` ).
    ENDCASE.
  ENDMETHOD.


  METHOD from_json.
    DATA(json) = zcl_axp_json_tree=>parse( body ).
    IF json->get_kind( ) <> zif_axp_json_node=>kind-object.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A JSON query body is an object` ).
    ENDIF.
    LOOP AT json->names( ) INTO DATA(name).
      IF substring( val = name len = 1 ) <> `$` OR find( val = name sub = `@` ) >= 0.
        RAISE EXCEPTION NEW zcx_axp_http_error(
          status  = 501
          code    = `NOT_IMPLEMENTED`
          message = |A JSON query body takes system query options like $filter only, not { name }| ).
      ENDIF.
      DATA(value) = json->get( name ).
      DATA(is_number) = xsdbool( name = `$top` OR name = `$skip` ).
      IF value->get_kind( ) <> COND string( WHEN is_number = abap_true THEN zif_axp_json_node=>kind-number
                                            ELSE zif_axp_json_node=>kind-string ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ name } must be a { COND string( WHEN is_number = abap_true THEN `number` ELSE `string` ) }| ).
      ENDIF.
      DATA(text) = COND string( WHEN is_number = abap_true THEN |{ value->as_number( ) }| ELSE value->as_string( ) ).
      result = result && COND string( WHEN result IS NOT INITIAL THEN `&` )
            && name && `=` && escape( val = text format = cl_abap_format=>e_uri_full ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
