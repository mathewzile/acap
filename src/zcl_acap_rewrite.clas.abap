"! URLs and payloads that stand for other requests: $entity, /$filter(...), /$each, /$ref, the content of a media
"! entity, and deltas that ZCL_ACAP_DELTA does not take. Each becomes the plain requests it means, so that rights,
"! checks, handlers and drafts work as for those
CLASS zcl_acap_rewrite DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! exec: runs a plain request, as a part of this one. call: the request; request: the HTTP request it came with.
    "! max_items: most entities /$each may change; max_media: most bytes of raw content
    METHODS constructor
      IMPORTING exec      TYPE REF TO zif_acap_exec
                service   TYPE zif_acap_model=>ty_service
                call      TYPE zif_acap_exec=>ty_call
                request   TYPE REF TO zif_axp_request
                version   TYPE string
                max_items TYPE i
                max_media TYPE i DEFAULT 0.

    "! The answer, or status 0 when the URL is a plain one
    METHODS run
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.

    "! A delta for a collection, one request for each change. Used where ZCL_ACAP_DELTA, which writes directly, does not
    "! do: entities with drafts, links, Prefer: return=representation and continue-on-error (each change is then
    "! committed by itself)
    CLASS-METHODS wants_delta
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                body          TYPE string
                prefer        TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS delta
      IMPORTING changes       TYPE REF TO zif_axp_json_node
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    TYPES ty_nodes TYPE STANDARD TABLE OF REF TO zif_axp_json_node WITH EMPTY KEY.
    DATA exec TYPE REF TO zif_acap_exec.
    DATA service TYPE zif_acap_model=>ty_service.
    DATA call TYPE zif_acap_exec=>ty_call.
    DATA request TYPE REF TO zif_axp_request.
    DATA version TYPE string.
    DATA max_items TYPE i.
    DATA max_media TYPE i.

    METHODS header
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE string.
    "! The value of a query option, decoded; the option is taken out of the call
    METHODS take_option
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE string.
    "! A request of its own. headers: only what it needs
    METHODS send
      IMPORTING method        TYPE string
                path          TYPE string
                query         TYPE string OPTIONAL
                body          TYPE string OPTIONAL
                headers       TYPE zif_acap_exec=>ty_headers OPTIONAL
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    "! /Orders/$filter(total gt 1)/$count becomes /Orders/$count?$filter=total gt 1
    METHODS lift_filter
      RAISING zcx_axp_http_error.
    METHODS each
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    METHODS references
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    METHODS media
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    "! Creates or removes the link between two entities: PUT, POST or DELETE of path/$ref. target: the other entity
    METHODS link
      IMPORTING method TYPE string
                path   TYPE string
                target TYPE string
      RAISING   zcx_axp_http_error.
    "! The keys of all entities of a collection, as objects
    METHODS keys_of
      IMPORTING path          TYPE string
                query         TYPE string
      RETURNING VALUE(result) TYPE ty_nodes
      RAISING   zcx_axp_http_error.
    "! (orderId='A',itemNo='1') for a URL. Empty if the object does not have all keys
    CLASS-METHODS predicate
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                node          TYPE REF TO zif_axp_json_node
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! The entity a path is about: the target of its last navigation, or its own
    METHODS entity_of
      IMPORTING resource      TYPE zif_acap_url=>ty_resource
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_entity.
    "! Orders('A') as a path below the service, from a relative or full URL; 400 if there is none
    METHODS local_path
      IMPORTING url           TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! The text of the first of these members that the object has
    CLASS-METHODS member
      IMPORTING node          TYPE REF TO zif_axp_json_node
                names         TYPE string_table
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    CLASS-METHODS not_allowed
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    METHODS body_of_call
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! One change of a delta; the JSON that stands for it in a representation
    METHODS change
      IMPORTING item          TYPE REF TO zif_axp_json_node
                entity        TYPE zif_acap_model=>ty_entity
                represent     TYPE abap_bool
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    CLASS-METHODS without_context
      IMPORTING body          TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_acap_rewrite IMPLEMENTATION.

  METHOD constructor.
    me->exec = exec.
    me->service = service.
    me->call = call.
    me->request = request.
    me->version = version.
    me->max_items = max_items.
    me->max_media = max_media.
    me->call-path = `/` && condense( val = replace( val = call-path sub = `%24` with = `$` occ = 0 ) del = `/` ).
  ENDMETHOD.


  METHOD run.
    IF call-path = `/$entity`.
      DATA(id) = take_option( `$id` ).
      IF id IS INITIAL.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$entity needs $id, the URL of an entity` ).
      ENDIF.
      call-path = local_path( id ).
      result = exec->execute( call = call request = request ).
      RETURN.
    ENDIF.
    IF call-path CS `/$filter(` OR call-path CS `/$filter%28`.
      lift_filter( ).
      DATA(changed) = abap_true.
    ENDIF.
    IF call-path CP `*/$each` OR call-path CP `*/$each/*`.
      result = each( ).
    ELSEIF call-path CP `*/$ref`.
      result = references( ).
    ELSE.
      result = media( ).
    ENDIF.
    IF result-status = 0 AND changed = abap_true.
      result = exec->execute( call = call request = request ).
    ENDIF.
  ENDMETHOD.


  METHOD header.
    LOOP AT call-headers INTO DATA(entry).
      IF to_lower( entry-name ) = name.
        result = entry-value.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD take_option.
    SPLIT call-query AT `&` INTO TABLE DATA(pairs).
    LOOP AT pairs INTO DATA(pair).
      DATA(key) = replace( val = substring_before( val = pair && `=` sub = `=` ) sub = `%24` with = `$` ).
      IF key = name.
        result = cl_web_http_utility=>unescape_url( replace( val = substring_after( val = pair sub = `=` ) sub = `+` with = ` ` occ = 0 ) ).
        DELETE pairs.
      ENDIF.
    ENDLOOP.
    call-query = concat_lines_of( table = pairs sep = `&` ).
  ENDMETHOD.


  METHOD send.
    DATA(sent) = VALUE zif_acap_exec=>ty_call( method = method path = path query = query base_url = call-base_url
                                               body = body headers = headers binary = abap_true ).
    LOOP AT call-headers INTO DATA(entry) WHERE name = `odata-maxversion` OR name = `accept-language`.
      APPEND entry TO sent-headers.
    ENDLOOP.
    IF body IS NOT INITIAL.
      APPEND VALUE #( name = `content-type` value = `application/json` ) TO sent-headers.
    ENDIF.
    result = exec->execute( call = sent request = request ).
    IF result-status >= 400.
      " a refusal that came as an answer (405)
      RAISE EXCEPTION NEW zcx_axp_http_error( status = result-status code = `REQUEST_FAILED` message = |{ method } { path } is refused| ).
    ENDIF.
  ENDMETHOD.


  METHOD lift_filter.
    DATA(path) = call-path.
    DATA filters TYPE string_table.
    DO.
      DATA(start) = find( val = path pcre = `/\$filter(\(|%28)` ).
      IF start < 0.
        EXIT.
      ENDIF.
      " up to the parenthesis that closes it, in the encoded text
      DATA(from) = find( val = path pcre = `(?<=/\$filter)(\(|%28)` ).
      DATA(rest) = substring( val = path off = from ).
      rest = replace( val = rest sub = `%28` with = `(` occ = 0 ).
      rest = replace( val = rest sub = `%29` with = `)` occ = 0 ).
      rest = replace( val = rest sub = `%27` with = `'` occ = 0 ).
      DATA(depth) = 0.
      DATA(quoted) = abap_false.
      DATA(end) = -1.
      DO strlen( rest ) TIMES.
        DATA(sign) = substring( val = rest off = sy-index - 1 len = 1 ).
        IF sign = `'`.
          quoted = xsdbool( quoted = abap_false ).
        ELSEIF quoted = abap_false AND sign = `(`.
          depth = depth + 1.
        ELSEIF quoted = abap_false AND sign = `)`.
          depth = depth - 1.
          IF depth = 0.
            end = sy-index.
            EXIT.
          ENDIF.
        ENDIF.
      ENDDO.
      IF end < 3.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `Write /$filter(<condition>) behind a collection` ).
      ENDIF.
      DATA(condition) = substring( val = rest off = 1 len = end - 2 ).
      condition = replace( val = condition sub = `+` with = `%2B` occ = 0 ).
      APPEND `(` && replace( val = condition sub = `&` with = `%26` occ = 0 ) && `)` TO filters.
      path = substring( val = path len = start ) && substring( val = rest off = end ).
    ENDDO.
    DATA(also) = take_option( `$filter` ).
    IF also IS NOT INITIAL.
      APPEND `(` && escape( val = also format = cl_abap_format=>e_uri_full ) && `)` TO filters.
    ENDIF.
    call-path = path.
    call-query = call-query && COND string( WHEN call-query IS NOT INITIAL THEN `&` )
              && `$filter=` && concat_lines_of( table = filters sep = `%20and%20` ).
    DATA(plain) = replace( val = path pcre = `/\$(each(/.*)?|count|ref)$` with = `` ).
    DATA(resource) = zcl_acap_url=>parse_path( path = plain service = service ).
    IF resource-property IS NOT INITIAL OR resource-operation IS NOT INITIAL
        OR ( resource-nav IS INITIAL AND resource-has_key = abap_true ) OR resource-nav_has_key = abap_true.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `/$filter(...) belongs to a collection` ).
    ENDIF.
  ENDMETHOD.


  METHOD local_path.
    DATA(rest) = url.
    IF matches( val = to_lower( rest ) pcre = `https?://.*` ).
      DATA(start) = find( val = rest sub = `/` off = 8 ).
      rest = COND #( WHEN start < 0 THEN `` ELSE substring( val = rest off = start ) ).
    ENDIF.
    DATA(base) = call-base_url && `/`.
    IF call-base_url IS NOT INITIAL AND rest CS base.
      " what stands before the mount point is the path of the HTTP service
      rest = substring( val = rest off = find( val = rest sub = base ) + strlen( base ) ).
    ENDIF.
    rest = condense( val = rest del = `/` ).
    IF rest IS INITIAL OR rest CS `?`.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ url } is not the URL of an entity| ).
    ENDIF.
    result = `/` && rest.
    DATA(resource) = zcl_acap_url=>parse_path( path = result service = service ).
    IF resource-property IS NOT INITIAL OR resource-operation IS NOT INITIAL OR resource-count = abap_true
        OR ( resource-nav IS INITIAL AND resource-has_key = abap_false )
        OR ( resource-nav IS NOT INITIAL AND resource-nav_has_key = abap_false
             AND NOT line_exists( service-entities[ name = resource-entity ]-associations[ name = resource-nav ] ) ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ url } is not the URL of an entity| ).
    ENDIF.
  ENDMETHOD.


  METHOD entity_of.
    result = service-entities[ name = resource-entity ].
    IF resource-nav IS NOT INITIAL.
      result = service-entities[ name = zcl_acap_expand=>nav_of( entity = result name = resource-nav )-target ].
    ENDIF.
  ENDMETHOD.


  METHOD member.
    LOOP AT names INTO DATA(name).
      IF node->has( name ) AND node->get( name )->get_kind( ) = zif_axp_json_node=>kind-string.
        result = node->get( name )->as_string( ).
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD not_allowed.
    result = NEW #( status = 405 code = `METHOD_NOT_ALLOWED` message = message ).
  ENDMETHOD.


  METHOD body_of_call.
    result = COND #( WHEN call-direct = abap_true THEN request->body_text( ) ELSE call-body ).
  ENDMETHOD.


  METHOD predicate.
    DATA parts TYPE string_table.
    LOOP AT entity-keys INTO DATA(name).
      DATA(field) = entity-fields[ name = name ].
      IF NOT node->has( field-prop ).
        " an active entity is what is meant without it
        IF name = zcl_acap_draft_model=>flag.
          CONTINUE.
        ENDIF.
        RETURN.
      ENDIF.
      DATA(value) = node->get( field-prop ).
      DATA(text) = ``.
      CASE value->get_kind( ).
        WHEN zif_axp_json_node=>kind-string.
          text = value->as_string( ).
          IF field-edm = `Edm.String`.
            text = `'` && escape( val = replace( val = text sub = `'` with = `''` occ = 0 ) format = cl_abap_format=>e_uri_full ) && `'`.
          ELSE.
            text = escape( val = text format = cl_abap_format=>e_uri_full ).
          ENDIF.
        WHEN zif_axp_json_node=>kind-number OR zif_axp_json_node=>kind-boolean.
          text = value->stringify( ).
        WHEN OTHERS.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ field-prop } is a key and needs a value| target = field-prop ).
      ENDCASE.
      APPEND |{ field-prop }={ text }| TO parts.
    ENDLOOP.
    IF lines( parts ) = 1.
      " one key has no name, as in every other answer
      parts[ 1 ] = substring_after( val = parts[ 1 ] sub = `=` ).
    ENDIF.
    result = |({ concat_lines_of( table = parts sep = `,` ) })|.
  ENDMETHOD.


  METHOD keys_of.
    DATA(skip) = 0.
    DO.
      DATA(reply) = send( method = `GET` path = path
                          query  = |$select=$key{ COND string( WHEN query IS NOT INITIAL THEN `&` ) }{ query }&$skip={ skip }| ).
      DATA(page) = zcl_axp_json_tree=>parse( reply-body ).
      DATA(rows) = page->get( `value` ).
      DO rows->size( ) TIMES.
        APPEND rows->at( sy-index ) TO result.
      ENDDO.
      IF lines( result ) > max_items.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 413
                                                code    = `PAYLOAD_TOO_LARGE`
                                                message = |$each changes at most { max_items } entities| ).
      ENDIF.
      IF NOT page->has( `@odata.nextLink` ) OR rows->size( ) = 0.
        EXIT.
      ENDIF.
      skip = lines( result ).
    ENDDO.
  ENDMETHOD.


  METHOD each.
    DATA(set) = substring_before( val = call-path sub = `/$each` ).
    DATA(tail) = substring_after( val = call-path sub = `/$each` ).
    DATA(method) = call-method.
    IF method <> `PATCH` AND method <> `DELETE` AND NOT ( method = `POST` AND tail IS NOT INITIAL ).
      RAISE EXCEPTION not_allowed( `$each takes PATCH, DELETE, or POST of an action behind it` ).
    ENDIF.
    DATA(resource) = zcl_acap_url=>parse_path( path = set service = service ).
    IF resource-property IS NOT INITIAL OR resource-operation IS NOT INITIAL
        OR ( resource-nav IS INITIAL AND resource-has_key = abap_true ) OR resource-nav_has_key = abap_true.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$each belongs to a collection` ).
    ENDIF.
    DATA(entity) = entity_of( resource ).
    DATA(represent) = xsdbool( to_lower( header( `prefer` ) ) CS `return=representation` ).
    DATA(body) = COND string( WHEN method <> `DELETE` THEN body_of_call( ) ).
    " what the client named are the entities as they are now
    DATA(headers) = VALUE zif_acap_exec=>ty_headers(
      ( name = `if-match` value = COND #( WHEN header( `if-match` ) IS INITIAL THEN `*` ELSE header( `if-match` ) ) )
      ( name = `prefer` value = COND #( WHEN represent = abap_true THEN `return=representation` ELSE `return=minimal` ) ) ).
    " the condition only: the rest of the options is about the answer. What would leave entities out must not be lost,
    " or more would be changed than was asked for
    DATA(condition) = ``.
    SPLIT call-query AT `&` INTO TABLE DATA(options).
    LOOP AT options INTO DATA(option).
      DATA(key) = to_lower( cl_web_http_utility=>unescape_url( substring_before( val = option && `=` sub = `=` ) ) ).
      CASE replace( val = key pcre = `^\$` with = `` ).
        WHEN `filter` OR `search`.
          option = |${ replace( val = key pcre = `^\$` with = `` ) }={ substring_after( val = option sub = `=` ) }|.
        WHEN `top` OR `skip` OR `skiptoken` OR `deltatoken` OR `apply` OR `compute`.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$each takes $filter and $search, not { key }| ).
        WHEN OTHERS.
          " a parameter alias belongs to the condition
          IF NOT key CP `@*`.
            CONTINUE.
          ENDIF.
      ENDCASE.
      condition = condition && COND string( WHEN condition IS NOT INITIAL THEN `&` ) && option.
    ENDLOOP.
    DATA answers TYPE string_table.
    LOOP AT keys_of( path = set query = condition ) INTO DATA(node).
      DATA(reply) = send( method = method path = set && predicate( entity = entity node = node ) && tail body = body headers = headers ).
      IF reply-body IS NOT INITIAL.
        APPEND without_context( reply-body ) TO answers.
      ENDIF.
    ENDLOOP.
    result-headers = VALUE #( ( name = `odata-version` value = version ) ).
    IF represent = abap_false OR method = `DELETE`.
      result-status = 204.
      RETURN.
    ENDIF.
    result-status = 200.
    APPEND VALUE #( name = `content-type` value = `application/json;odata.metadata=minimal` ) TO result-headers.
    APPEND VALUE #( name = `preference-applied` value = `return=representation` ) TO result-headers.
    result-body = |\{"@odata.context":"{ repeat( val = `../` occ = strlen( condense( call-path ) ) - strlen( replace( val = call-path sub = `/` with = `` occ = 0 ) ) - 1 ) }|
               && |$metadata#{ entity-name }","value":[{ concat_lines_of( table = answers sep = `,` ) }]\}|.
  ENDMETHOD.


  METHOD without_context.
    result = replace( val = body pcre = `^\{"@odata\.context":"[^"]*",?` with = `{` ).
  ENDMETHOD.


  METHOD references.
    DATA(path) = substring( val = call-path len = strlen( call-path ) - 5 ).
    DATA(resource) = zcl_acap_url=>parse_path( path = path service = service ).
    IF resource-property IS NOT INITIAL OR resource-operation IS NOT INITIAL OR resource-count = abap_true.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$ref belongs to entities` ).
    ENDIF.
    result-headers = VALUE #( ( name = `odata-version` value = version ) ).
    IF call-method <> `GET` AND call-method <> `HEAD`.
      DATA(id) = take_option( `$id` ).
      IF call-method = `POST` OR call-method = `PUT`.
        id = member( node = zcl_acap_body=>parse( content_type = header( `content-type` ) text = body_of_call( ) )
                     names = VALUE #( ( `@odata.id` ) ( `@id` ) ) ).
        IF id IS INITIAL.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `Send the other entity as {"@odata.id": "<its URL>"}` ).
        ENDIF.
      ENDIF.
      link( method = call-method path = path target = id ).
      result-status = 204.
      RETURN.
    ENDIF.

    DATA(entity) = entity_of( resource ).
    DATA(options) = VALUE string_table( ).
    SPLIT call-query AT `&` INTO TABLE DATA(pairs).
    LOOP AT pairs INTO DATA(pair).
      DATA(plain) = replace( val = pair sub = `%24` with = `$` ).
      IF pair IS NOT INITIAL AND NOT plain CP `$select=*` AND NOT plain CP `$expand=*`.
        APPEND pair TO options.
      ENDIF.
    ENDLOOP.
    INSERT `$select=$key` INTO options INDEX 1.
    DATA(reply) = send( method = `GET` path = path query = concat_lines_of( table = options sep = `&` )
                        headers = VALUE #( ( LINES OF COND #( WHEN header( `prefer` ) IS NOT INITIAL
                                                              THEN VALUE zif_acap_exec=>ty_headers( ( name = `prefer` value = header( `prefer` ) ) ) ) ) ) ).
    IF reply-status = 204.
      result-status = 204.
      RETURN.
    ENDIF.
    DATA(tree) = zcl_axp_json_tree=>parse( reply-body ).
    " one level more than the entities themselves
    DATA(up) = `../` && match( val = member( node = tree names = VALUE #( ( `@odata.context` ) ) ) pcre = `^(\.\./)*` ).
    APPEND VALUE #( name = `content-type` value = `application/json;odata.metadata=minimal` ) TO result-headers.
    result-status = 200.
    IF NOT tree->has( `value` ).
      DATA(one) = |{ entity-name }{ predicate( entity = entity node = tree ) }|.
      result-body = |\{"@odata.context":"{ up }$metadata#$ref","@odata.id":"{ escape( val = one format = cl_abap_format=>e_json_string ) }"\}|.
    ELSE.
      DATA(list) = tree->get( `value` ).
      DATA ids TYPE string_table.
      DO list->size( ) TIMES.
        one = |{ entity-name }{ predicate( entity = entity node = list->at( sy-index ) ) }|.
        APPEND |\{"@odata.id":"{ escape( val = one format = cl_abap_format=>e_json_string ) }"\}| TO ids.
      ENDDO.
      DATA(count) = COND string( WHEN tree->has( `@odata.count` ) THEN |,"@odata.count":{ tree->get( `@odata.count` )->stringify( ) }| ).
      DATA(next) = member( node = tree names = VALUE #( ( `@odata.nextLink` ) ) ).
      IF next IS NOT INITIAL.
        " relative to the folder of the entities, which is one level above this URL
        next = |,"@odata.nextLink":"$ref?{ escape( val = substring_after( val = next sub = `?` ) format = cl_abap_format=>e_json_string ) }"|.
      ENDIF.
      result-body = |\{"@odata.context":"{ up }$metadata#Collection($ref)"{ count },"value":[{ concat_lines_of( table = ids sep = `,` ) }]{ next }\}|.
    ENDIF.
    IF call-method = `HEAD`.
      CLEAR result-body.
    ENDIF.
  ENDMETHOD.


  METHOD link.
    DATA(resource) = zcl_acap_url=>parse_path( path = path service = service ).
    IF resource-nav IS INITIAL.
      RAISE EXCEPTION not_allowed( `Only a navigation property has links that can be changed` ).
    ENDIF.
    DATA(entity) = service-entities[ name = resource-entity ].
    DATA(nav) = zcl_acap_expand=>nav_of( entity = entity name = resource-nav ).
    IF nav-owned = abap_true OR nav-of_draft = abap_true.
      RAISE EXCEPTION not_allowed( |{ nav-name } is a composition: its entities are created and deleted with their parent, not linked| ).
    ENDIF.
    DATA(other) = service-entities[ name = nav-target ].
    DATA(any) = VALUE zif_acap_exec=>ty_headers( ( name = `if-match` value = COND #( WHEN header( `if-match` ) IS INITIAL THEN `*`
                                                                                    ELSE header( `if-match` ) ) )
                                                 ( name = `prefer` value = `return=minimal` ) ).

    IF line_exists( entity-associations[ name = nav-name ] ).
      IF method = `POST`.
        RAISE EXCEPTION not_allowed( |{ nav-name } leads to one entity: PUT sets it, DELETE removes the link| ).
      ENDIF.
      DATA(value) = `null`.
      IF method = `PUT`.
        value = |"{ escape( val = substring( val = local_path( target ) off = 1 ) format = cl_abap_format=>e_json_string ) }"|.
      ENDIF.
      send( method = `PATCH` path = substring( val = path len = find( val = path sub = `/` occ = -1 ) )
            body = |\{"{ nav-name }@odata.bind":{ value }\}| headers = any ).
      RETURN.
    ENDIF.

    " many entities point here: the link is in their fields
    IF method = `PUT`.
      RAISE EXCEPTION not_allowed( |{ nav-name } leads to many entities: POST adds one, DELETE with $id removes one| ).
    ENDIF.
    DATA(owner) = replace( val = path pcre = `/[^/]*$` with = `` ).
    DATA(far) = ``.
    IF resource-nav_has_key = abap_true.
      " the key may hold a parenthesis itself
      DATA(last) = substring( val = path off = find( val = path sub = `/` occ = -1 ) ).
      far = `/` && other-name && substring( val = last off = find( val = last sub = `(` ) ).
      send( method = `GET` path = path query = `$select=$key` ).
    ELSEIF target IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Name the entity to remove from { nav-name }: ?$id=<its URL>| ).
    ELSE.
      far = local_path( target ).
      DATA(meant) = zcl_acap_url=>parse_path( path = far service = service ).
      IF meant-entity <> other-name OR meant-nav IS NOT INITIAL.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ target } is not one of { other-name }| ).
      ENDIF.
    ENDIF.
    DATA(wanted) = concat_lines_of( table = VALUE string_table( FOR link IN nav-links ( entity-fields[ name = link-parent_field ]-prop ) ) sep = `,` ).
    DATA(near) = zcl_axp_json_tree=>parse( send( method = `GET` path = owner query = `$select=` && wanted )-body ).
    IF method = `DELETE` AND resource-nav_has_key = abap_false.
      " it must be one of them
      DATA(own) = COND string( WHEN nav-links IS NOT INITIAL
                               THEN concat_lines_of( table = VALUE string_table( FOR link IN nav-links
                                                                                 ( other-fields[ name = link-child_field ]-prop ) ) sep = `,` ) ).
      DATA(there) = zcl_axp_json_tree=>parse( send( method = `GET` path = far query = `$select=` && own )-body ).
      LOOP AT nav-links INTO DATA(pair).
        IF there->get( other-fields[ name = pair-child_field ]-prop )->stringify( )
            <> near->get( entity-fields[ name = pair-parent_field ]-prop )->stringify( ).
          RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |{ target } is not in { nav-name }| ).
        ENDIF.
      ENDLOOP.
    ENDIF.
    DATA(body) = zcl_axp_json_tree=>object( ).
    LOOP AT nav-links INTO pair.
      IF line_exists( other-keys[ table_line = pair-child_field ] ).
        " a key of the other entity is part of its name and never changes
        RAISE EXCEPTION not_allowed( |The link { nav-name } is part of the key of { other-name } and cannot be changed| ).
      ENDIF.
      body->set( name  = other-fields[ name = pair-child_field ]-prop
                 value = COND #( WHEN method = `POST` THEN near->get( entity-fields[ name = pair-parent_field ]-prop )
                                 ELSE zcl_axp_json_tree=>null( ) ) ).
    ENDLOOP.
    send( method = `PATCH` path = far body = body->stringify( ) headers = any ).
  ENDMETHOD.


  METHOD media.
    DATA(of_value) = xsdbool( call-path CP `*/$value` ).
    IF of_value = abap_false AND call-method <> `POST`.
      RETURN.
    ENDIF.
    DATA(has_media) = abap_false.
    LOOP AT service-entities TRANSPORTING NO FIELDS WHERE media_stream IS NOT INITIAL.
      has_media = abap_true.
      EXIT.
    ENDLOOP.
    IF has_media = abap_false.
      RETURN.
    ENDIF.
    DATA(path) = COND string( WHEN of_value = abap_true THEN substring( val = call-path len = strlen( call-path ) - 7 ) ELSE call-path ).
    DATA(resource) = zcl_acap_url=>parse_path( path = path service = service ).
    IF resource-property IS NOT INITIAL OR resource-operation IS NOT INITIAL OR resource-count = abap_true.
      RETURN.
    ENDIF.
    DATA(entity) = entity_of( resource ).
    IF entity-media_stream IS INITIAL.
      RETURN.
    ENDIF.
    DATA(stream) = entity-streams[ name = entity-media_stream ].
    IF of_value = abap_true.
      call-path = path && `/` && stream-prop.
      result = exec->execute( call = call request = request ).
      RETURN.
    ENDIF.
    " POST of the content itself creates the entity; its other properties follow with PATCH
    DATA(type) = header( `content-type` ).
    IF type IS INITIAL OR to_lower( type ) CS `json` OR ( call-direct = abap_false AND call-bytes IS INITIAL ).
      RETURN.
    ENDIF.
    DATA(body) = zcl_axp_json_tree=>object( ).
    DATA(bytes) = COND xstring( WHEN call-direct = abap_true THEN request->body_binary( ) ELSE call-bytes ).
    zcl_acap_media=>check_upload( content = bytes max_size = max_media ).
    body->set( name = stream-prop value = NEW zcl_acap_bytes( bytes ) ).
    body->set( name = entity-fields[ name = stream-media_type ]-prop value = zcl_axp_json_tree=>text( type ) ).
    call-direct = abap_false.
    call-content = body.
    CLEAR: call-body, call-bytes.
    LOOP AT call-headers ASSIGNING FIELD-SYMBOL(<header>) WHERE name = `content-type`.
      <header>-value = `application/json`.
    ENDLOOP.
    result = exec->execute( call = call request = request ).
  ENDMETHOD.


  METHOD wants_delta.
    DATA(preferred) = to_lower( prefer ).
    result = xsdbool( entity-draft-root IS NOT INITIAL OR preferred CS `return=representation` OR preferred CS `continue-on-error`
                      OR body CS `$link"` OR body CS `$deletedLink"` ).
  ENDMETHOD.


  METHOD delta.
    DATA(resource) = zcl_acap_url=>parse_path( path = call-path service = service ).
    DATA(entity) = entity_of( resource ).
    DATA(items) = changes->get( `value` ).
    IF items->get_kind( ) <> zif_axp_json_node=>kind-array.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The changes of a delta must be an array` ).
    ENDIF.
    IF items->size( ) > max_items.
      RAISE EXCEPTION NEW zcx_axp_http_error( status = 413 code = `PAYLOAD_TOO_LARGE` message = |A delta holds at most { max_items } changes| ).
    ENDIF.
    DATA(prefer) = to_lower( header( `prefer` ) ).
    DATA(represent) = xsdbool( prefer CS `return=representation` ).
    DATA(goes_on) = xsdbool( prefer CS `continue-on-error` ).
    IF goes_on = abap_true AND call-direct = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A delta inside $batch is all or nothing: leave out continue-on-error` ).
    ENDIF.
    DATA answers TYPE string_table.
    DATA(failed) = abap_false.
    DO items->size( ) TIMES.
      DATA(item) = items->at( sy-index ).
      IF item->get_kind( ) <> zif_axp_json_node=>kind-object.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `Every change of a delta must be an object` ).
      ENDIF.
      IF goes_on = abap_false.
        APPEND change( item = item entity = entity represent = represent ) TO answers.
        CONTINUE.
      ENDIF.
      TRY.
          APPEND change( item = item entity = entity represent = represent ) TO answers.
          COMMIT WORK.
        CATCH zcx_axp_http_error INTO DATA(error).
          ROLLBACK WORK.
          failed = abap_true.
          DATA(what) = COND string( WHEN item->has( `@removed` ) OR item->has( `@odata.removed` ) THEN `delete` ELSE `update` ).
          DATA(reason) = |"@Core.DataModificationException":\{"failedOperation":"{ what }","responseCode":{ error->status },"info":\{|
                      && |"code":"{ escape( val = error->code format = cl_abap_format=>e_json_string ) }",|
                      && |"message":"{ escape( val = error->message format = cl_abap_format=>e_json_string ) }"\}\}|.
          DATA(sent) = item->stringify( ).
          APPEND `{` && reason && COND string( WHEN sent = `{}` THEN `}` ELSE `,` && substring( val = sent off = 1 ) ) TO answers.
      ENDTRY.
    ENDDO.
    result-headers = VALUE #( ( name = `odata-version` value = version ) ).
    IF goes_on = abap_true.
      APPEND VALUE #( name = `preference-applied` value = COND #( WHEN represent = abap_true THEN `return=representation, odata.continue-on-error`
                                                                  ELSE `odata.continue-on-error` ) ) TO result-headers.
    ELSEIF represent = abap_true.
      APPEND VALUE #( name = `preference-applied` value = `return=representation` ) TO result-headers.
    ENDIF.
    IF represent = abap_false AND failed = abap_false.
      result-status = 204.
      RETURN.
    ENDIF.
    result-status = 200.
    APPEND VALUE #( name = `content-type` value = `application/json;odata.metadata=minimal` ) TO result-headers.
    DELETE answers WHERE table_line IS INITIAL.
    result-body = |\{"@odata.context":"{ repeat( val = `../` occ = resource-depth - 1 ) }$metadata#{ entity-name }/$delta","value":[|
               && concat_lines_of( table = answers sep = `,` ) && `]}`.
  ENDMETHOD.


  METHOD change.
    DATA(context) = member( node = item names = VALUE #( ( `@context` ) ( `@odata.context` ) ) ).
    IF context CP `*$link` OR context CP `*$deletedLink`.
      DATA(source) = local_path( member( node = item names = VALUE #( ( `source` ) ) ) ) && `/`
                  && member( node = item names = VALUE #( ( `relationship` ) ) ).
      DATA(target) = member( node = item names = VALUE #( ( `target` ) ) ).
      DATA(resource) = zcl_acap_url=>parse_path( path = source service = service ).
      link( path   = source
            target = target
            method = COND #( WHEN context CP `*$deletedLink` THEN `DELETE`
                             WHEN line_exists( service-entities[ name = resource-entity ]-associations[ name = resource-nav ] ) THEN `PUT`
                             ELSE `POST` ) ).
      IF represent = abap_true.
        result = item->stringify( ).
      ENDIF.
      RETURN.
    ENDIF.

    DATA(old_form) = xsdbool( context CP `*$deletedEntity` AND NOT item->has( `@removed` ) ).
    DATA(removed) = xsdbool( old_form = abap_true OR item->has( `@removed` ) OR item->has( `@odata.removed` ) ).
    DATA(id) = member( node = item names = COND #( WHEN old_form = abap_true THEN VALUE #( ( `@id` ) ( `@odata.id` ) ( `id` ) )
                                                   ELSE VALUE #( ( `@id` ) ( `@odata.id` ) ) ) ).
    DATA(key) = COND string( WHEN id IS INITIAL THEN predicate( entity = entity node = item )
                             ELSE match( val = local_path( id ) pcre = `\([^/]*\)$` ) ).
    IF key IS INITIAL AND ( removed = abap_true OR id IS NOT INITIAL ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |A change of { entity-name } does not name all keys| ).
    ENDIF.
    DATA(exists) = xsdbool( id IS NOT INITIAL OR removed = abap_true ).
    IF exists = abap_false AND key IS NOT INITIAL.
      TRY.
          send( method = `GET` path = call-path && key query = `$select=$key` ).
          exists = abap_true.
        CATCH zcx_axp_http_error INTO DATA(missing).
          IF missing->status <> 404.
            RAISE EXCEPTION missing.
          ENDIF.
      ENDTRY.
    ENDIF.
    DATA(etag) = member( node = item names = VALUE #( ( `@etag` ) ( `@odata.etag` ) ) ).
    DATA(headers) = VALUE zif_acap_exec=>ty_headers(
      ( name = `prefer` value = COND #( WHEN represent = abap_true THEN `return=representation` ELSE `return=minimal` ) ) ).
    IF etag IS NOT INITIAL AND exists = abap_true.
      APPEND VALUE #( name = `if-match` value = etag ) TO headers.
    ENDIF.
    IF removed = abap_true.
      send( method = `DELETE` path = call-path && key headers = headers ).
      IF represent = abap_true.
        result = |\{"@removed":\{"reason":"deleted"\},"@id":"{ escape( val = entity-name && key format = cl_abap_format=>e_json_string ) }"\}|.
      ENDIF.
      RETURN.
    ENDIF.
    DATA(body) = zcl_axp_json_tree=>parse( item->stringify( ) ).
    LOOP AT body->names( ) INTO DATA(name).
      IF name CP `@*`.
        body->remove( name ).
      ENDIF.
    ENDLOOP.
    DATA(reply) = send( method  = COND #( WHEN exists = abap_true THEN `PATCH` ELSE `POST` )
                        path    = call-path && COND string( WHEN exists = abap_true THEN key )
                        body    = body->stringify( )
                        headers = headers ).
    IF represent = abap_true AND reply-body IS NOT INITIAL.
      result = without_context( reply-body ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
