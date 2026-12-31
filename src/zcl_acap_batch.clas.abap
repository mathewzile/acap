"! $batch as multipart/mixed (OData 4.0 section 11.7). Parts run in the order sent. Each change set
"! (and each write outside one) is committed when it succeeded and rolled back when it did not
"! (ADR-005). Without Prefer: odata.continue-on-error, the first failed write stops the batch.
CLASS zcl_acap_batch DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_result,
        content_type TYPE string,
        body         TYPE string,
        "! Preference-Applied value, if any
        applied      TYPE string,
      END OF ty_result.

    CONSTANTS max_requests TYPE i VALUE 1000.

    "! The reason phrase of a status line
    CLASS-METHODS status_text
      IMPORTING status        TYPE i
      RETURNING VALUE(result) TYPE string.

    "! max_response: characters of the answer after which no further request is run (0: no limit)
    METHODS constructor
      IMPORTING service      TYPE REF TO zif_acap_exec
                max_response TYPE i DEFAULT 0.

    METHODS run
      IMPORTING content_type  TYPE string
                body          TYPE string
                prefer        TYPE string
                base_url      TYPE string
                request       TYPE REF TO zif_axp_request
      RETURNING VALUE(result) TYPE ty_result
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_request,
        content_id TYPE string,
        call       TYPE zif_acap_exec=>ty_call,
        "! JSON: the requests and groups that must have succeeded
        depends    TYPE string_table,
      END OF ty_request,
      ty_requests TYPE STANDARD TABLE OF ty_request WITH EMPTY KEY,
      BEGIN OF ty_item,
        is_changeset TYPE abap_bool,
        "! JSON: the atomicityGroup
        group        TYPE string,
        requests     TYPE ty_requests,
      END OF ty_item,
      ty_items TYPE STANDARD TABLE OF ty_item WITH EMPTY KEY,
      BEGIN OF ty_raw,
        lines TYPE string_table,
      END OF ty_raw,
      ty_raws TYPE STANDARD TABLE OF ty_raw WITH EMPTY KEY,
      BEGIN OF ty_done,
        content_id TYPE string,
        reply      TYPE zif_acap_exec=>ty_reply,
      END OF ty_done,
      ty_dones TYPE STANDARD TABLE OF ty_done WITH EMPTY KEY.

    DATA service TYPE REF TO zif_acap_exec.
    DATA max_response TYPE i.

    CLASS-METHODS boundary_of
      IMPORTING content_type  TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    CLASS-METHODS split_parts
      IMPORTING lines         TYPE string_table
                boundary      TYPE string
      RETURNING VALUE(result) TYPE ty_raws.
    "! The MIME headers of a part and the lines after them
    CLASS-METHODS split_mime
      IMPORTING lines   TYPE string_table
      EXPORTING headers TYPE zif_acap_exec=>ty_headers
                content TYPE string_table.
    CLASS-METHODS parse_request
      IMPORTING lines         TYPE string_table
                base_url      TYPE string
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_call
      RAISING   zcx_axp_http_error.
    CLASS-METHODS parse_items
      IMPORTING body          TYPE string
                boundary      TYPE string
                base_url      TYPE string
      RETURNING VALUE(result) TYPE ty_items
      RAISING   zcx_axp_http_error.
    "! The JSON format of 4.01: { "requests": [ { "id", "method", "url", "atomicityGroup", "dependsOn", "headers", "body" } ] }
    CLASS-METHODS parse_json
      IMPORTING body          TYPE string
                base_url      TYPE string
      RETURNING VALUE(result) TYPE ty_items
      RAISING   zcx_axp_http_error.
    "! Path and query below the service
    CLASS-METHODS take_url
      IMPORTING url  TYPE string
      CHANGING  call TYPE zif_acap_exec=>ty_call.
    CLASS-METHODS json_text
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE string.
    "! One response object of a JSON batch
    CLASS-METHODS json_part
      IMPORTING done          TYPE ty_done
                group         TYPE string
      RETURNING VALUE(result) TYPE string.
    "! 424: something this request depends on has failed
    CLASS-METHODS dependency_failed
      IMPORTING content_id    TYPE string
      RETURNING VALUE(result) TYPE ty_done.
    CLASS-METHODS header_of
      IMPORTING headers       TYPE zif_acap_exec=>ty_headers
                name          TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS part_text
      IMPORTING done          TYPE ty_done
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS failure
      IMPORTING error         TYPE REF TO cx_root
                content_id    TYPE string
                in_changeset  TYPE abap_bool
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply.
    CLASS-METHODS new_boundary
      IMPORTING prefix        TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS is_write
      IMPORTING method        TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    "! $1/Tasks: the first segment names the Content-ID of an earlier request; it stands for the
    "! path of the entity that request created (its Location header)
    CLASS-METHODS resolve_reference
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                dones         TYPE ty_dones
                known         TYPE ty_dones
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_call
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_batch IMPLEMENTATION.

  METHOD constructor.
    me->service = service.
    me->max_response = max_response.
  ENDMETHOD.


  METHOD boundary_of.
    DATA(type) = condense( content_type ).
    IF NOT matches( val = to_lower( type ) pcre = `multipart/mixed.*` ).
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 415
                                              code    = `UNSUPPORTED_MEDIA_TYPE`
                                              message = `A batch is multipart/mixed or application/json` ).
    ENDIF.
    DATA(after) = substring_after( val = type sub = `boundary=` ).
    IF after IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The batch has no boundary` ).
    ENDIF.
    after = substring_before( val = after && `;` sub = `;` ).
    result = condense( val = after del = `" ` ).
    IF result IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The batch has an empty boundary` ).
    ENDIF.
  ENDMETHOD.


  METHOD split_parts.
    DATA open TYPE abap_bool.
    DATA current TYPE string_table.
    DATA(delimiter) = `--` && boundary.
    LOOP AT lines INTO DATA(line).
      DATA(text) = condense( line ).
      IF text = delimiter OR text = delimiter && `--`.
        IF open = abap_true.
          APPEND VALUE #( lines = current ) TO result.
        ENDIF.
        CLEAR current.
        open = xsdbool( text = delimiter ).
        IF open = abap_false.
          RETURN.
        ENDIF.
        CONTINUE.
      ENDIF.
      IF open = abap_true.
        APPEND line TO current.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD split_mime.
    DATA in_headers TYPE abap_bool VALUE abap_true.
    CLEAR: headers, content.
    LOOP AT lines INTO DATA(line).
      IF in_headers = abap_true.
        IF condense( line ) = ``.
          in_headers = abap_false.
          CONTINUE.
        ENDIF.
        DATA(colon) = find( val = line sub = `:` ).
        IF colon > 0.
          APPEND VALUE #( name  = to_lower( condense( substring( val = line len = colon ) ) )
                          value = condense( substring( val = line off = colon + 1 ) ) ) TO headers.
        ENDIF.
      ELSE.
        APPEND line TO content.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD header_of.
    result = VALUE #( headers[ name = name ]-value OPTIONAL ).
  ENDMETHOD.


  METHOD parse_request.
    DATA(first) = 1.
    WHILE first <= lines( lines ) AND condense( lines[ first ] ) = ``.
      first = first + 1.
    ENDWHILE.
    IF first > lines( lines ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A part of the batch is empty` ).
    ENDIF.
    SPLIT condense( lines[ first ] ) AT ` ` INTO DATA(method) DATA(url) DATA(version).
    IF method IS INITIAL OR url IS INITIAL OR NOT matches( val = version pcre = `HTTP/1\.[01]` ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A part of the batch has no valid request line` ).
    ENDIF.
    result-method = to_upper( method ).
    result-base_url = base_url.
    take_url( EXPORTING url = url CHANGING call = result ).

    DATA in_headers TYPE abap_bool VALUE abap_true.
    DATA body_lines TYPE string_table.
    DATA index TYPE i.
    index = first + 1.
    WHILE index <= lines( lines ).
      DATA(line) = lines[ index ].
      IF in_headers = abap_true.
        IF condense( line ) = ``.
          in_headers = abap_false.
        ELSE.
          DATA(colon) = find( val = line sub = `:` ).
          IF colon > 0.
            APPEND VALUE #( name  = to_lower( condense( substring( val = line len = colon ) ) )
                            value = condense( substring( val = line off = colon + 1 ) ) ) TO result-headers.
          ENDIF.
        ENDIF.
      ELSE.
        APPEND line TO body_lines.
      ENDIF.
      index = index + 1.
    ENDWHILE.
    WHILE lines( body_lines ) > 0 AND condense( body_lines[ lines( body_lines ) ] ) = ``.
      DELETE body_lines INDEX lines( body_lines ).
    ENDWHILE.
    result-body = concat_lines_of( table = body_lines sep = cl_abap_char_utilities=>newline ).
  ENDMETHOD.


  METHOD parse_items.
    DATA(lines) = VALUE string_table( ).
    SPLIT replace( val = body sub = cl_abap_char_utilities=>cr_lf with = cl_abap_char_utilities=>newline occ = 0 )
          AT cl_abap_char_utilities=>newline INTO TABLE lines.
    DATA total TYPE i.
    LOOP AT split_parts( lines = lines boundary = boundary ) INTO DATA(raw).
      split_mime( EXPORTING lines = raw-lines IMPORTING headers = DATA(headers) content = DATA(content) ).
      DATA(type) = to_lower( header_of( headers = headers name = `content-type` ) ).
      DATA(item) = VALUE ty_item( ).
      IF matches( val = type pcre = `multipart/mixed.*` ).
        item-is_changeset = abap_true.
        LOOP AT split_parts( lines = content boundary = boundary_of( header_of( headers = headers name = `content-type` ) ) )
             INTO DATA(inner).
          split_mime( EXPORTING lines = inner-lines IMPORTING headers = DATA(inner_headers) content = DATA(inner_content) ).
          APPEND VALUE #( content_id = header_of( headers = inner_headers name = `content-id` )
                          call       = parse_request( lines = inner_content base_url = base_url ) ) TO item-requests.
          CLEAR: inner_headers, inner_content.
        ENDLOOP.
        IF item-requests IS INITIAL.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A change set has no request` ).
        ENDIF.
      ELSEIF matches( val = type pcre = `application/http.*` ).
        APPEND VALUE #( content_id = header_of( headers = headers name = `content-id` )
                        call       = parse_request( lines = content base_url = base_url ) ) TO item-requests.
      ELSE.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A part of the batch is neither application/http nor a change set` ).
      ENDIF.
      total = total + lines( item-requests ).
      IF total > max_requests.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 413
                                                code    = `PAYLOAD_TOO_LARGE`
                                                message = |A batch holds at most { max_requests } requests| ).
      ENDIF.
      APPEND item TO result.
    ENDLOOP.
    IF result IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The batch has no part` ).
    ENDIF.
  ENDMETHOD.


  METHOD take_url.
    " absolute or root-relative URLs are cut down to what is below the service
    DATA(rest) = url.
    IF matches( val = to_lower( rest ) pcre = `https?://.*` ).
      DATA(start) = find( val = rest sub = `/` off = 8 ).
      rest = COND #( WHEN start < 0 THEN `/` ELSE substring( val = rest off = start ) ).
    ENDIF.
    IF call-base_url IS NOT INITIAL AND find( val = rest sub = call-base_url ) = 0.
      rest = substring( val = rest off = strlen( call-base_url ) ).
    ENDIF.
    IF rest IS INITIAL OR NOT rest CP `/*`.
      rest = `/` && rest.
    ENDIF.
    call-path = substring_before( val = rest && `?` sub = `?` ).
    call-query = substring_after( val = rest sub = `?` ).
  ENDMETHOD.


  METHOD parse_json.
    DATA(document) = zcl_axp_json_tree=>parse( body ).
    IF document->get_kind( ) <> zif_axp_json_node=>kind-object OR NOT document->has( `requests` ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A JSON batch is an object with the array requests` ).
    ENDIF.
    DATA(requests) = document->get( `requests` ).
    IF requests->get_kind( ) <> zif_axp_json_node=>kind-array OR requests->size( ) = 0.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The batch has no request` ).
    ENDIF.
    IF requests->size( ) > max_requests.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 413
                                              code    = `PAYLOAD_TOO_LARGE`
                                              message = |A batch holds at most { max_requests } requests| ).
    ENDIF.
    " ids and groups share one name space
    DATA names TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.
    DO requests->size( ) TIMES.
      DATA(node) = requests->at( sy-index ).
      IF node->get_kind( ) <> zif_axp_json_node=>kind-object OR NOT node->has( `id` ) OR NOT node->has( `method` ) OR NOT node->has( `url` ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `Every request of a JSON batch has id, method and url` ).
      ENDIF.
      DATA(entry) = VALUE ty_request( content_id = node->get( `id` )->as_string( ) ).
      DATA(group) = COND string( WHEN node->has( `atomicityGroup` ) THEN node->get( `atomicityGroup` )->as_string( ) ).
      DATA(goes_on) = xsdbool( group IS NOT INITIAL AND result IS NOT INITIAL AND result[ lines( result ) ]-group = group ).
      IF group IS NOT INITIAL AND goes_on = abap_false.
        INSERT group INTO TABLE names.
        IF sy-subrc <> 0.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |The requests of the group { group } must follow each other| ).
        ENDIF.
      ENDIF.
      IF node->has( `dependsOn` ).
        DATA(list) = node->get( `dependsOn` ).
        DO list->size( ) TIMES.
          DATA(before) = list->at( sy-index )->as_string( ).
          IF NOT line_exists( names[ table_line = before ] ) OR before = group.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request(
              message = |Request { entry-content_id } depends on { before }, which is no request or group before it| ).
          ENDIF.
          APPEND before TO entry-depends.
        ENDDO.
      ENDIF.
      INSERT entry-content_id INTO TABLE names.
      IF sy-subrc <> 0.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |The id { entry-content_id } occurs twice| ).
      ENDIF.

      entry-call = VALUE #( method = to_upper( node->get( `method` )->as_string( ) ) base_url = base_url binary = abap_true ).
      take_url( EXPORTING url = node->get( `url` )->as_string( ) CHANGING call = entry-call ).
      IF node->has( `headers` ).
        DATA(headers) = node->get( `headers` ).
        LOOP AT headers->names( ) INTO DATA(name).
          APPEND VALUE #( name = to_lower( name ) value = headers->get( name )->as_string( ) ) TO entry-call-headers.
        ENDLOOP.
      ENDIF.
      IF node->has( `body` ).
        DATA(content) = node->get( `body` ).
        DATA(type) = to_lower( header_of( headers = entry-call-headers name = `content-type` ) ).
        IF type IS INITIAL.
          type = `application/json`.
          APPEND VALUE #( name = `content-type` value = type ) TO entry-call-headers.
        ENDIF.
        IF content->get_kind( ) <> zif_axp_json_node=>kind-string OR type CS `json`.
          entry-call-body = content->stringify( ).
        ELSEIF type CP `text/*`.
          entry-call-body = content->as_string( ).
          entry-call-bytes = cl_abap_conv_codepage=>create_out( )->convert( entry-call-body ).
        ELSE.
          DATA(encoded) = translate( val = content->as_string( ) from = `-_` to = `+/` ).
          WHILE strlen( encoded ) MOD 4 <> 0.
            encoded = encoded && `=`.
          ENDWHILE.
          TRY.
              entry-call-bytes = cl_web_http_utility=>decode_x_base64( encoded ).
            CATCH cx_root.
              RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |The body of request { entry-content_id } is not valid base64url| ).
          ENDTRY.
        ENDIF.
      ENDIF.

      IF goes_on = abap_true.
        ASSIGN result[ lines( result ) ] TO FIELD-SYMBOL(<item>).
        APPEND entry TO <item>-requests.
      ELSE.
        APPEND VALUE #( is_changeset = xsdbool( group IS NOT INITIAL ) group = group requests = VALUE #( ( entry ) ) ) TO result.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD json_text.
    result = `"` && escape( val = text format = cl_abap_format=>e_json_string ) && `"`.
  ENDMETHOD.


  METHOD json_part.
    result = `{"id":` && json_text( done-content_id )
          && COND string( WHEN group IS NOT INITIAL THEN `,"atomicityGroup":` && json_text( group ) )
          && |,"status":{ done-reply-status }|.
    DATA(headers) = VALUE string_table( FOR header IN done-reply-headers
                                        ( json_text( header-name ) && `:` && json_text( header-value ) ) ).
    IF headers IS NOT INITIAL.
      result = result && `,"headers":{` && concat_lines_of( table = headers sep = `,` ) && `}`.
    ENDIF.
    IF done-reply-data IS NOT INITIAL.
      result = result && `,"body":"`
            && translate( val = condense( val = cl_web_http_utility=>encode_x_base64( done-reply-data ) del = `=` ) from = `+/` to = `-_` ) && `"`.
    ELSEIF done-reply-body IS NOT INITIAL.
      result = result && `,"body":`
            && COND string( WHEN to_lower( header_of( headers = done-reply-headers name = `content-type` ) ) CS `json` THEN done-reply-body
                            ELSE json_text( done-reply-body ) ).
    ENDIF.
    result = result && `}`.
  ENDMETHOD.


  METHOD dependency_failed.
    result = VALUE #( content_id = content_id
                      reply      = failure( error        = NEW zcx_axp_http_error( status  = 424
                                                                                   code    = `FAILED_DEPENDENCY`
                                                                                   message = `A request that this one depends on has failed` )
                                            content_id   = content_id
                                            in_changeset = abap_false ) ).
  ENDMETHOD.


  METHOD status_text.
    result = SWITCH #( status
               WHEN 200 THEN `OK`
               WHEN 201 THEN `Created`
               WHEN 204 THEN `No Content`
               WHEN 304 THEN `Not Modified`
               WHEN 400 THEN `Bad Request`
               WHEN 403 THEN `Forbidden`
               WHEN 404 THEN `Not Found`
               WHEN 405 THEN `Method Not Allowed`
               WHEN 406 THEN `Not Acceptable`
               WHEN 409 THEN `Conflict`
               WHEN 412 THEN `Precondition Failed`
               WHEN 415 THEN `Unsupported Media Type`
               WHEN 206 THEN `Partial Content`
               WHEN 416 THEN `Range Not Satisfiable`
               WHEN 424 THEN `Failed Dependency`
               WHEN 428 THEN `Precondition Required`
               WHEN 501 THEN `Not Implemented`
               ELSE COND #( WHEN status < 400 THEN `OK` WHEN status < 500 THEN `Bad Request` ELSE `Internal Server Error` ) ).
  ENDMETHOD.


  METHOD part_text.
    DATA(crlf) = cl_abap_char_utilities=>cr_lf.
    result = `Content-Type: application/http` && crlf && `Content-Transfer-Encoding: binary` && crlf.
    IF done-content_id IS NOT INITIAL.
      result = result && `Content-ID: ` && done-content_id && crlf.
    ENDIF.
    result = result && crlf && |HTTP/1.1 { done-reply-status } { status_text( done-reply-status ) }| && crlf.
    LOOP AT done-reply-headers INTO DATA(header).
      result = result && header-name && `: ` && header-value && crlf.
    ENDLOOP.
    IF done-reply-body IS NOT INITIAL.
      result = result && |Content-Length: { xstrlen( cl_abap_conv_codepage=>create_out( )->convert( done-reply-body ) ) }| && crlf.
    ENDIF.
    result = result && crlf && done-reply-body.
  ENDMETHOD.


  METHOD failure.
    DATA(status) = 500.
    DATA(code) = `INTERNAL_SERVER_ERROR`.
    DATA(message) = `Internal server error`.
    " the property the error is about, and the single errors when there are several
    DATA(more) = ``.
    IF error IS INSTANCE OF zcx_axp_http_error.
      DATA(http) = CAST zcx_axp_http_error( error ).
      status = http->status.
      code = http->code.
      message = http->message.
      IF http->target IS NOT INITIAL.
        more = |,"target":"{ escape( val = http->target format = cl_abap_format=>e_json_string ) }"|.
      ENDIF.
      IF http->details IS NOT INITIAL.
        more = more && |,"details":[|
            && concat_lines_of( sep   = `,`
                                table = VALUE string_table( FOR detail IN http->details
                                  ( |\{"code":"{ escape( val = detail-code format = cl_abap_format=>e_json_string ) }",|
                                 && |"message":"{ escape( val = detail-message format = cl_abap_format=>e_json_string ) }",|
                                 && |"target":"{ escape( val = detail-target format = cl_abap_format=>e_json_string ) }",|
                                 && |"@Common.numericSeverity":4\}| ) ) ) && `]`.
      ENDIF.
    ENDIF.
    result-status = status.
    result-headers = VALUE #( ( name = `odata-version` value = `4.0` )
                              ( name = `content-type` value = `application/json; charset=utf-8` ) ).
    result-body = |\{"error":\{"code":"{ escape( val = code format = cl_abap_format=>e_json_string ) }",|
               && |"message":"{ escape( val = message format = cl_abap_format=>e_json_string ) }",|
               && |"@Common.numericSeverity":4{ more }|
               && COND string( WHEN in_changeset = abap_true AND content_id IS NOT INITIAL
                               THEN |,"@Core.ContentID":"{ escape( val = content_id format = cl_abap_format=>e_json_string ) }"| )
               && |\}\}|.
  ENDMETHOD.


  METHOD new_boundary.
    TRY.
        result = prefix && to_lower( cl_system_uuid=>create_uuid_c32_static( ) ).
      CATCH cx_uuid_error.
        result = prefix && |{ utclong_current( ) }|.
        result = replace( val = result sub = ` ` with = `_` occ = 0 ).
    ENDTRY.
  ENDMETHOD.


  METHOD is_write.
    result = xsdbool( method <> `GET` AND method <> `HEAD` ).
  ENDMETHOD.


  METHOD resolve_reference.
    result = call.
    IF substring( val = call-path len = 2 ) <> `/$`.
      RETURN.
    ENDIF.
    DATA(rest) = substring( val = call-path off = 2 ).
    DATA(head) = substring_before( val = rest && `/` sub = `/` ).
    DATA(tail) = substring( val = rest off = strlen( head ) ).
    IF head = `metadata` OR head = `batch` OR head = `crossjoin` OR head = `all` OR head = `entity` OR head = `root`.
      RETURN.
    ENDIF.
    DATA(location) = ``.
    LOOP AT known INTO DATA(done) WHERE content_id = head.
      location = VALUE #( done-reply-headers[ name = `location` ]-value OPTIONAL ).
    ENDLOOP.
    LOOP AT dones INTO done WHERE content_id = head.
      location = VALUE #( done-reply-headers[ name = `location` ]-value OPTIONAL ).
    ENDLOOP.
    IF location IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request(
        message = |${ head } refers to a request with that Content-ID that created no entity before this one| ).
    ENDIF.
    IF matches( val = to_lower( location ) pcre = `https?://.*` ).
      location = substring( val = location off = find( val = location sub = `/` off = 8 ) ).
    ENDIF.
    IF call-base_url IS NOT INITIAL AND find( val = location sub = call-base_url ) = 0.
      location = substring( val = location off = strlen( call-base_url ) ).
    ENDIF.
    IF substring( val = location len = 1 ) <> `/`.
      location = `/` && location.
    ENDIF.
    result-path = location && tail.
  ENDMETHOD.


  METHOD run.
    DATA(json) = xsdbool( to_lower( condense( content_type ) ) CP `application/json*` ).
    DATA(items) = COND ty_items( WHEN json = abap_true THEN parse_json( body = body base_url = base_url )
                                 ELSE parse_items( body = body boundary = boundary_of( content_type ) base_url = base_url ) ).
    DATA answers TYPE string_table.
    " the ids and groups that failed
    DATA broken TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.
    DATA(continue) = xsdbool( find( val = to_lower( prefer ) sub = `continue-on-error` ) >= 0 ).
    IF continue = abap_true.
      result-applied = `odata.continue-on-error`.
    ENDIF.
    DATA(crlf) = cl_abap_char_utilities=>cr_lf.
    DATA(batch_boundary) = new_boundary( `b_` ).
    result-content_type = COND #( WHEN json = abap_true THEN `application/json` ELSE `multipart/mixed; boundary=` && batch_boundary ).
    DATA stop TYPE abap_bool.
    DATA length TYPE i.
    " the answers of the change sets and requests that are finished: $<Content-ID> in a later URL refers to them
    DATA known TYPE ty_dones.

    LOOP AT items INTO DATA(item).
      IF stop = abap_true.
        EXIT.
      ENDIF.
      DATA(dones) = VALUE ty_dones( ).
      DATA(failed) = abap_false.
      DATA(wrote) = abap_false.

      " what has run is reported; nothing more runs once the answer is full
      IF max_response > 0 AND ( strlen( result-body ) >= max_response OR length >= max_response ).
        DATA(full) = failure( error        = NEW zcx_axp_http_error( status  = 413
                                                                     code    = `PAYLOAD_TOO_LARGE`
                                                                     message = `The answer of the batch is full: send the rest in another batch` )
                              content_id   = VALUE #( item-requests[ 1 ]-content_id OPTIONAL )
                              in_changeset = item-is_changeset ).
        IF json = abap_true.
          APPEND json_part( done = VALUE #( content_id = item-requests[ 1 ]-content_id reply = full ) group = item-group ) TO answers.
          EXIT.
        ENDIF.
        result-body = result-body && `--` && batch_boundary && crlf
                   && part_text( VALUE #( content_id = VALUE #( item-requests[ 1 ]-content_id OPTIONAL ) reply = full ) ) && crlf.
        EXIT.
      ENDIF.

      " what depends on something that failed is not run
      DATA(blocked) = abap_false.
      LOOP AT item-requests INTO DATA(waiting).
        LOOP AT waiting-depends INTO DATA(needed).
          blocked = xsdbool( blocked = abap_true OR line_exists( broken[ table_line = needed ] ) ).
        ENDLOOP.
      ENDLOOP.
      IF blocked = abap_true.
        INSERT item-group INTO TABLE broken.
        LOOP AT item-requests INTO waiting.
          INSERT waiting-content_id INTO TABLE broken.
          APPEND json_part( done = dependency_failed( waiting-content_id ) group = item-group ) TO answers.
        ENDLOOP.
        CONTINUE.
      ENDIF.

      LOOP AT item-requests INTO DATA(entry).
        TRY.
            DATA(reply) = service->execute( call    = resolve_reference( call = entry-call dones = dones known = known )
                                            request = request ).
            IF is_write( entry-call-method ) = abap_true.
              wrote = abap_true.
            ENDIF.
            IF reply-status >= 400.
              failed = abap_true.
            ENDIF.
            APPEND VALUE #( content_id = entry-content_id reply = reply ) TO dones.
          CATCH zcx_axp_http_error cx_root INTO DATA(error).
            failed = abap_true.
            IF is_write( entry-call-method ) = abap_true.
              wrote = abap_true.
            ENDIF.
            APPEND VALUE #( content_id = entry-content_id
                            reply      = failure( error = error content_id = entry-content_id
                                                  in_changeset = item-is_changeset ) ) TO dones.
        ENDTRY.
        IF failed = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.

      " a change set is all or nothing: one error part stands for all of it
      IF failed = abap_true.
        IF wrote = abap_true.
          ROLLBACK WORK.
          " the reasons why a draft could not be activated are kept with the draft
          IF zcl_acap_draft=>store_pending( ) = abap_true.
            COMMIT WORK.
          ENDIF.
        ENDIF.
        IF item-is_changeset = abap_true.
          DATA(last) = dones[ lines( dones ) ].
          CLEAR dones.
          APPEND last TO dones.
        ENDIF.
        IF wrote = abap_true AND continue = abap_false.
          stop = abap_true.
        ENDIF.
      ELSEIF wrote = abap_true.
        COMMIT WORK.
      ENDIF.
      IF failed = abap_false.
        APPEND LINES OF dones TO known.
      ENDIF.

      IF json = abap_true.
        " in JSON every request of a failed group has an answer
        LOOP AT item-requests INTO waiting.
          DATA(answer) = VALUE #( dones[ content_id = waiting-content_id ] DEFAULT dependency_failed( waiting-content_id ) ).
          IF failed = abap_true.
            INSERT waiting-content_id INTO TABLE broken.
          ENDIF.
          APPEND json_part( done = answer group = item-group ) TO answers.
          length = length + strlen( answers[ lines( answers ) ] ).
        ENDLOOP.
        IF failed = abap_true.
          INSERT item-group INTO TABLE broken.
        ENDIF.
        CONTINUE.
      ENDIF.

      result-body = result-body && `--` && batch_boundary && crlf.
      IF item-is_changeset = abap_true AND failed = abap_false.
        DATA(set_boundary) = new_boundary( `cs_` ).
        result-body = result-body && `Content-Type: multipart/mixed; boundary=` && set_boundary && crlf && crlf.
        LOOP AT dones INTO DATA(done).
          result-body = result-body && `--` && set_boundary && crlf && part_text( done ) && crlf.
        ENDLOOP.
        result-body = result-body && `--` && set_boundary && `--` && crlf.
      ELSEIF item-is_changeset = abap_true.
        " a failed change set answers with the error part alone
        set_boundary = new_boundary( `cs_` ).
        result-body = result-body && `Content-Type: multipart/mixed; boundary=` && set_boundary && crlf && crlf
                   && `--` && set_boundary && crlf && part_text( dones[ 1 ] ) && crlf
                   && `--` && set_boundary && `--` && crlf.
      ELSE.
        result-body = result-body && part_text( dones[ 1 ] ) && crlf.
      ENDIF.
    ENDLOOP.
    IF json = abap_true.
      result-body = `{"responses":[` && concat_lines_of( table = answers sep = `,` ) && `]}`.
      RETURN.
    ENDIF.
    result-body = result-body && `--` && batch_boundary && `--` && crlf.
  ENDMETHOD.

ENDCLASS.
