"! Calls a service from ABAP, in the same process: the same @auth, handlers and rules as over HTTP, and the
"! same transaction as the caller (nothing is committed). Paths are relative to the service root:
"! Projects('P1')?$expand=Tasks. A refusal comes as zcx_axp_http_error.
"! A failed write that already ran a handler or changed a row cannot be undone on its own. Inside an ACAP
"! request the whole request is then refused with that error, even if you catch it. A caller that is not an
"! ACAP request asks take_failure( ) and rolls back itself.
CLASS zcl_acap_client DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! request: what handlers see as the request; pass context->request inside a handler
    METHODS constructor
      IMPORTING service TYPE REF TO zif_acap_exec
                request TYPE REF TO zif_axp_request OPTIONAL.

    METHODS get
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.
    "! The body of a GET as text, such as a $count
    METHODS get_text
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! POST on a collection; the created entity
    METHODS create
      IMPORTING path          TYPE string
                body          TYPE REF TO zif_axp_json_node
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.
    "! PATCH. An entity with @etag wants one, or * to write whatever its state
    METHODS update
      IMPORTING path TYPE string
                body TYPE REF TO zif_axp_json_node
                etag TYPE string OPTIONAL
      RAISING   zcx_axp_http_error.
    METHODS delete
      IMPORTING path TYPE string
                etag TYPE string OPTIONAL
      RAISING   zcx_axp_http_error.
    "! POST of an action; no result when it returns nothing
    METHODS action
      IMPORTING path          TYPE string
                body          TYPE REF TO zif_axp_json_node OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.

    "! How many calls of a client are running
    CLASS-DATA depth TYPE i READ-ONLY.
    "! The first failed write that left changes behind, if any; it is forgotten by asking
    CLASS-METHODS take_failure
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    "! Used by ACAP: a handler ran or a row was changed
    CLASS-METHODS touched.

  PRIVATE SECTION.
    CLASS-DATA effects TYPE i.
    CLASS-DATA failure TYPE REF TO zcx_axp_http_error.

    DATA service TYPE REF TO zif_acap_exec.
    DATA request TYPE REF TO zif_axp_request.

    METHODS send
      IMPORTING method        TYPE string
                path          TYPE string
                body          TYPE string OPTIONAL
                etag          TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_client IMPLEMENTATION.

  METHOD constructor.
    me->service = service.
    me->request = request.
  ENDMETHOD.


  METHOD touched.
    effects = effects + 1.
  ENDMETHOD.


  METHOD take_failure.
    result = failure.
    CLEAR failure.
  ENDMETHOD.


  METHOD get.
    result = zcl_axp_json_tree=>parse( send( method = `GET` path = path ) ).
  ENDMETHOD.


  METHOD get_text.
    result = send( method = `GET` path = path ).
  ENDMETHOD.


  METHOD create.
    result = zcl_axp_json_tree=>parse( send( method = `POST` path = path body = body->stringify( ) ) ).
  ENDMETHOD.


  METHOD update.
    send( method = `PATCH` path = path body = body->stringify( ) etag = etag ).
  ENDMETHOD.


  METHOD delete.
    send( method = `DELETE` path = path etag = etag ).
  ENDMETHOD.


  METHOD action.
    DATA(answer) = send( method = `POST` path = path
                         body = COND #( WHEN body IS BOUND THEN body->stringify( ) ELSE `{}` ) ).
    IF answer IS NOT INITIAL.
      result = zcl_axp_json_tree=>parse( answer ).
    ENDIF.
  ENDMETHOD.


  METHOD send.
    DATA(relative) = replace( val = shift_left( val = path sub = `/` ) sub = ` ` with = `%20` occ = 0 ).
    SPLIT relative AT `?` INTO DATA(resource) DATA(query).
    DATA headers TYPE zif_acap_exec=>ty_headers.
    IF body IS NOT INITIAL.
      APPEND VALUE #( name = `content-type` value = `application/json` ) TO headers.
    ENDIF.
    IF etag IS NOT INITIAL.
      APPEND VALUE #( name = `if-match` value = etag ) TO headers.
    ENDIF.
    DATA(call) = VALUE zif_acap_exec=>ty_call( method  = method
                                               path    = `/` && resource
                                               query   = query
                                               headers = headers
                                               body    = body ).
    DATA(seen) = request.
    IF seen IS NOT BOUND.
      seen = NEW zcl_axp_request( NEW zcl_axp_adapter_fake( method  = method
                                                            path    = call-path
                                                            query   = query
                                                            headers = CORRESPONDING #( headers )
                                                            body    = body ) ).
    ENDIF.

    DATA reply TYPE zif_acap_exec=>ty_reply.
    DATA(before) = effects.
    depth = depth + 1.
    TRY.
        reply = service->execute( call = call request = seen ).
        depth = depth - 1.
      CATCH zcx_axp_http_error INTO DATA(refused).
        depth = depth - 1.
        IF method <> `GET` AND effects <> before AND failure IS NOT BOUND.
          failure = refused.
        ENDIF.
        RAISE EXCEPTION refused.
    ENDTRY.
    " refusals that are answers, such as 405, have changed nothing
    IF reply-status >= 400.
      RAISE EXCEPTION NEW zcx_axp_http_error(
        status  = reply-status
        code    = match( val = reply-body pcre = `(?<="code":")[^"]*` )
        message = match( val = reply-body pcre = `(?<="message":")[^"]*` ) ).
    ENDIF.
    result = reply-body.
  ENDMETHOD.

ENDCLASS.
