"! Base class of an OData service: implement zif_acap_service~define and mount the
"! class with app->subtree( )
CLASS zcl_acap_service DEFINITION
  PUBLIC
  ABSTRACT
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.
    INTERFACES zif_acap_service ABSTRACT METHODS define.
    INTERFACES zif_acap_exec.
    " F9 in ADT on the class of a service checks its declaration, annotations included, and writes the result to the
    " console. Reads no data and changes nothing
    INTERFACES if_oo_adt_classrun.

    "! reader: where the fields of a table entity come from; RTTI if omitted
    METHODS constructor
      IMPORTING reader TYPE REF TO zif_acap_meta_reader OPTIONAL.

    "! The model, built from the declaration on first use
    METHODS get_model
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.

  PROTECTED SECTION.
    "! Most rows of one response; a larger result continues in @odata.nextLink
    DATA max_page_size TYPE i VALUE 1000.

    "! The check behind @auth: an implementation of zif_acap_authority with AUTHORITY-CHECK statements written out.
    "! Left empty, every entity that declares @auth is refused (403).
    DATA authority TYPE REF TO zif_acap_authority.

    "! Where the numbers of @numberrange keys come from; left empty, the number range object (ZCL_ACAP_NUMBERS)
    DATA numbers TYPE REF TO zif_acap_numbers.

    "! Actions honour Prefer: respond-async (202 and a status monitor under $async). Off by default: the request
    "! is committed to a table and run in the background by a new instance of the class without parameters
    DATA async TYPE abap_bool.
    "! Where those requests wait; left empty, the table and the background framework (ZCL_ACAP_ASYNC_STORE)
    DATA async_store TYPE REF TO zif_acap_async_store.

    "! Most entities the lists of one write may hold (deep insert, delta): more is 413
    DATA max_write_items TYPE i VALUE 10000.
    "! Most rows all $expand of one read may fetch together: more is 400
    DATA max_expand_total TYPE i VALUE 100000.
    "! A $batch whose answer has grown to this many characters runs no further request (413 for the next)
    DATA max_batch_response TYPE i VALUE 20000000.

    "! Most bytes one upload of raw content may have (PUT on a stream or on a binary $value): 10 MB
    DATA max_media_size TYPE i VALUE 10485760.

    "! Registers custom logic for an entity (name as declared), usually in the constructor.
    "! phase: zif_acap_handler=>phase; event: zif_acap_handler=>event, or empty for all three.
    "! before may change the row or refuse; on replaces the database write; after sees the result.
    METHODS register
      IMPORTING phase   TYPE string
                entity  TYPE string
                event   TYPE string OPTIONAL
                handler TYPE REF TO zif_acap_handler.

  PRIVATE SECTION.
    DATA handlers TYPE zif_acap_handler=>ty_registrations.
    DATA in_batch TYPE abap_bool.
    "! A request that another one consists of (ZCL_ACAP_REWRITE) is running
    DATA nested TYPE abap_bool.
    "! Range of a download: 206 with a part of the bytes, or 416
    METHODS cut_range
      IMPORTING call  TYPE zif_acap_exec=>ty_call
                etag  TYPE string
      CHANGING  reply TYPE zif_acap_exec=>ty_reply.
    DATA switch_read TYPE abap_bool.
    DATA switch_level TYPE i.
    METHODS store
      RETURNING VALUE(result) TYPE REF TO zif_acap_async_store.
    "! The full URL of the status monitor of a job
    METHODS monitor_url
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                request       TYPE REF TO zif_axp_request
                id            TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS queue
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                request       TYPE REF TO zif_axp_request
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    "! GET and DELETE on $async/{id}
    METHODS monitor
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                request       TYPE REF TO zif_axp_request
                id            TYPE string
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    METHODS write
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                request       TYPE REF TO zif_axp_request
                service       TYPE zif_acap_model=>ty_service
                resource      TYPE zif_acap_url=>ty_resource
                ieee754       TYPE abap_bool
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    "! run_call, with the request log
    METHODS logged
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                request       TYPE REF TO zif_axp_request
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    "! The work of execute, without the log
    METHODS run_call
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                request       TYPE REF TO zif_axp_request
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    "! The full path of the folder that the next link of a $query is relative to, ending with /
    METHODS folder_of
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                request       TYPE REF TO zif_axp_request
      RETURNING VALUE(result) TYPE string.
    METHODS hdr
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                name          TYPE string
      RETURNING VALUE(result) TYPE string.
    "! 405 with an Allow header
    METHODS not_allowed
      IMPORTING message       TYPE string
                version       TYPE string DEFAULT `4.0`
                allow         TYPE string DEFAULT `GET, HEAD`
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply.
    "! The JSON object a PUT or DELETE of a property stands for: {prop: value} or {prop: null}.
    "! The JSON object of a create or an update
    METHODS body_of
      IMPORTING call          TYPE zif_acap_exec=>ty_call
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.
    "! raw: the body is the bytes of a stream or of a binary $value; a stream also sets its media type
    METHODS property_body
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                resource      TYPE zif_acap_url=>ty_resource
                call          TYPE zif_acap_exec=>ty_call
                raw           TYPE abap_bool DEFAULT abap_false
                data          TYPE xstring OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.
    "! An action (POST) or function (GET) of the declaration
    METHODS operate
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                request       TYPE REF TO zif_axp_request
                service       TYPE zif_acap_model=>ty_service
                resource      TYPE zif_acap_url=>ty_resource
                ieee754       TYPE abap_bool
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    "! The OData-Version of the response: the highest of 4.0, 4.01 and 4.02 that OData-MaxVersion allows; 4.0 without it
    METHODS negotiated
      IMPORTING maximum       TYPE string
      RETURNING VALUE(result) TYPE string.
    DATA reader TYPE REF TO zif_acap_meta_reader.
    DATA model TYPE zif_acap_model=>ty_service.
    DATA loaded TYPE abap_bool.

    METHODS check_versions
      IMPORTING call TYPE zif_acap_exec=>ty_call
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_service IMPLEMENTATION.

  METHOD constructor.
    me->reader = COND #( WHEN reader IS BOUND THEN reader ELSE NEW zcl_acap_meta_rtti( ) ).
  ENDMETHOD.


  METHOD register.
    DATA(wanted) = to_upper( event ).
    DATA(events) = VALUE string_table( ( wanted ) ).
    IF to_lower( entity ) CP |*{ zcl_acap_draft_model=>suffix }|.
      " drafts have events with names of their own for the same writes
      events = VALUE #( ( SWITCH #( wanted WHEN zif_acap_handler=>event-new THEN zif_acap_handler=>event-create
                                           WHEN zif_acap_handler=>event-patch THEN zif_acap_handler=>event-update
                                           WHEN zif_acap_handler=>event-discard OR `CANCEL` THEN zif_acap_handler=>event-delete
                                           ELSE wanted ) ) ).
    ELSEIF wanted = zif_acap_handler=>event-save.
      events = VALUE #( ( zif_acap_handler=>event-create ) ( zif_acap_handler=>event-update ) ).
    ENDIF.
    LOOP AT events INTO DATA(name).
      APPEND VALUE #( phase = to_upper( phase ) entity = entity event = name handler = handler ) TO handlers.
    ENDLOOP.
  ENDMETHOD.


  METHOD hdr.
    LOOP AT call-headers INTO DATA(header).
      IF to_lower( header-name ) = name.
        result = header-value.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD negotiated.
    result = `4.0`.
    IF NOT matches( val = maximum pcre = `[0-9]+(\.[0-9]+)?` ).
      RETURN.
    ENDIF.
    DATA(wanted) = CONV decfloat34( maximum ).
    IF wanted >= CONV decfloat34( `4.02` ).
      result = `4.02`.
    ELSEIF wanted >= CONV decfloat34( `4.01` ).
      result = `4.01`.
    ENDIF.
  ENDMETHOD.


  METHOD not_allowed.
    result = VALUE #( status  = 405
                      headers = VALUE #( ( name = `odata-version` value = version )
                                         ( name = `allow` value = allow )
                                         ( name = `content-type` value = `application/json; charset=utf-8` ) )
                      body    = |\{"error":\{"code":"METHOD_NOT_ALLOWED","message":"{ escape( val = message format = cl_abap_format=>e_json_string ) }",|
                             && |"target":"","details":[]\}\}| ).
  ENDMETHOD.


  METHOD body_of.
    result = COND #( WHEN call-content IS BOUND THEN call-content
                     ELSE zcl_acap_body=>parse( content_type = hdr( call = call name = `content-type` ) text = call-body ) ).
  ENDMETHOD.


  METHOD property_body.
    DATA(is_stream) = xsdbool( line_exists( entity-streams[ name = resource-property ] ) ).
    DATA(field) = COND zif_acap_model=>ty_field( WHEN is_stream = abap_true THEN entity-streams[ name = resource-property ]
                                                 ELSE entity-fields[ name = resource-property ] ).
    IF field-is_key = abap_true.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ field-prop } is a key and cannot be changed| target = field-prop ).
    ENDIF.
    IF field-read_only = abap_true.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ field-prop } is read only| target = field-prop ).
    ENDIF.
    IF call-method = `DELETE`.
      result = zcl_axp_json_tree=>parse( |\{"{ field-prop }":null\}| ).
      IF is_stream = abap_true.
        result->set( name = entity-fields[ name = field-media_type ]-prop value = zcl_axp_json_tree=>parse( `null` ) ).
      ENDIF.
      RETURN.
    ENDIF.
    result = zcl_axp_json_tree=>parse( `{}` ).
    IF raw = abap_true.
      " through the same update as JSON: ETag, handlers, stamps and checks apply
      result->set( name = field-prop value = NEW zcl_acap_bytes( data ) ).
      IF is_stream = abap_true.
        DATA(media_type) = hdr( call = call name = `content-type` ).
        result->set( name  = entity-fields[ name = field-media_type ]-prop
                     value = zcl_axp_json_tree=>text( COND #( WHEN media_type IS INITIAL THEN `application/octet-stream`
                                                             ELSE media_type ) ) ).
      ENDIF.
      RETURN.
    ENDIF.
    IF resource-raw_value = abap_true.
      " the body is the value itself
      CASE field-edm.
        WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64` OR `Edm.Decimal` OR `Edm.Double`.
          IF NOT matches( val = condense( call-body ) pcre = `-?[0-9]{1,30}(\.[0-9]{1,30})?` ).
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ field-prop } must be a number| target = field-prop ).
          ENDIF.
          result->set( name = field-prop value = zcl_axp_json_tree=>number( CONV decfloat34( condense( call-body ) ) ) ).
        WHEN OTHERS.
          result->set( name = field-prop value = zcl_axp_json_tree=>text( call-body ) ).
      ENDCASE.
      RETURN.
    ENDIF.
    DATA(body) = zcl_acap_body=>parse( content_type = hdr( call = call name = `content-type` ) text = call-body ).
    IF NOT body->has( `value` ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Send the value as \{"value": ...\} or PUT it to { field-prop }/$value| ).
    ENDIF.
    result->set( name = field-prop value = body->get( `value` ) ).
  ENDMETHOD.


  METHOD operate.
    DATA(method) = call-method.
    DATA(version) = negotiated( hdr( call = call name = `odata-maxversion` ) ).
    DATA(op) = service-operations[ name = resource-operation entity = resource-entity ].
    IF op-is_function = abap_true AND method <> `GET` AND method <> `HEAD`.
      result = not_allowed( message = |function { op-name } is called with GET| version = version allow = `GET, HEAD` ).
      RETURN.
    ENDIF.
    IF op-is_function = abap_false AND method <> `POST`.
      result = not_allowed( message = |action { op-name } is called with POST| version = version allow = `POST` ).
      RETURN.
    ENDIF.
    DATA(messages) = NEW zcl_acap_messages( ).
    result = NEW zcl_acap_operation( service       = service
                                     handlers      = handlers
                                     request       = request
                                     access        = NEW zcl_acap_access( authority )
                                     messages      = messages
                                     numbers       = numbers
                                     max_items     = max_write_items
                                     max_page_size = max_page_size
                                     version       = version
                                     ieee754       = ieee754 )->run( call = call resource = resource ).
    IF method = `HEAD`.
      CLEAR result-body.
    ENDIF.
  ENDMETHOD.


  METHOD write.
    DATA(method) = call-method.
    DATA(version) = negotiated( hdr( call = call name = `odata-maxversion` ) ).
    result-headers = VALUE #( ( name = `odata-version` value = version ) ).
    DATA(entity) = service-entities[ name = resource-entity ].
    DATA(keys) = resource-keys.
    DATA(has_key) = resource-has_key.
    " Orders('A')/Items: the target of the write is the child; the parent must exist
    DATA(through) = xsdbool( resource-nav IS NOT INITIAL ).
    DATA parent_entity TYPE zif_acap_model=>ty_entity.
    DATA composition TYPE zif_acap_model=>ty_composition.
    IF through = abap_true.
      IF NOT line_exists( entity-compositions[ name = resource-nav ] ).
        result = not_allowed( message = |{ resource-nav } is an association and read only| version = version ).
        RETURN.
      ENDIF.
      parent_entity = entity.
      composition = entity-compositions[ name = resource-nav ].
      entity = service-entities[ name = composition-target ].
      keys = resource-nav_keys.
      " Orders('A')/Detail: one entity, its keys come from the parent
      DATA(to_one) = xsdbool( composition-many = abap_false ).
      has_key = xsdbool( resource-nav_has_key = abap_true OR to_one = abap_true ).
    ENDIF.
    DATA(collection) = xsdbool( has_key = abap_false AND resource-property IS INITIAL
                                AND resource-count = abap_false AND resource-raw_value = abap_false ).
    DATA(single) = xsdbool( has_key = abap_true AND resource-property IS INITIAL
                            AND resource-count = abap_false AND resource-raw_value = abap_false ).
    IF method = `POST` AND collection = abap_false.
      " say what was meant: the message names the way to do what the caller probably wanted
      IF resource-count = abap_true OR resource-raw_value = abap_true.
        result = not_allowed( message = `$count and $value are read only: use GET` version = version allow = `GET, HEAD` ).
      ELSEIF resource-property IS NOT INITIAL.
        result = not_allowed( message = |POST is not allowed on a property: use PUT to set it, DELETE to empty it, or PATCH the entity|
                              version = version allow = `GET, HEAD, PUT, DELETE` ).
      ELSEIF to_one = abap_true.
        result = not_allowed( message = |{ resource-nav } is one entity: PATCH or PUT { resource-nav } creates or changes it|
                              version = version allow = `GET, HEAD, PATCH, PUT, DELETE` ).
      ELSE.
        result = not_allowed( message = |POST goes to an entity set, not to one entity: POST { entity-name } creates one, PATCH { entity-name }(key) changes one|
                              version = version ).
      ENDIF.
      RETURN.
    ENDIF.
    " Orders('A')/customer and Orders('A')/customer/$value: PUT sets the property, DELETE empties it
    DATA(property_call) = xsdbool( resource-property IS NOT INITIAL AND resource-count = abap_false
                                   AND has_key = abap_true AND through = abap_false ).
    IF property_call = abap_true AND method <> `PUT` AND method <> `DELETE`.
      result = not_allowed( message = |{ method } is not allowed on a property: use PUT or DELETE, or PATCH the entity|
                            version = version allow = `GET, HEAD, PUT, DELETE` ).
      RETURN.
    ENDIF.
    " PATCH of a collection with a delta payload: all its changes or none. Answered with 204
    IF method = `PATCH` AND collection = abap_true AND call-body CS `$delta`.
      DATA(changes) = zcl_acap_body=>parse( content_type = hdr( call = call name = `content-type` ) text = call-body ).
      IF zcl_acap_delta=>is_delta( changes ).
        IF line_exists( service-entities[ internal = abap_true ] )
            OR zcl_acap_rewrite=>wants_delta( entity = entity body = call-body prefer = hdr( call = call name = `prefer` ) ) = abap_true.
          DATA(before) = nested.
          nested = abap_true.
          TRY.
              result = NEW zcl_acap_rewrite( exec = me service = service call = call request = request version = version
                                             max_items = max_write_items )->delta( changes ).
            CATCH zcx_axp_http_error INTO DATA(refused).
              nested = before.
              RAISE EXCEPTION refused.
          ENDTRY.
          nested = before.
          RETURN.
        ENDIF.
        DATA(notes) = NEW zcl_acap_messages( ).
        DATA(bulk) = NEW zcl_acap_write( service = service handlers = handlers request = request
                                         access = NEW zcl_acap_access( authority ) messages = notes numbers = numbers
                                         max_items = max_write_items ).
        DATA owner_row TYPE REF TO data.
        IF through = abap_true.
          owner_row = bulk->fetch( entity = parent_entity keys = resource-keys streams = abap_false ).
          IF owner_row IS NOT BOUND.
            RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No { parent_entity-name } with this key| ).
          ENDIF.
          NEW zcl_acap_access( authority )->check_row(
            entity = parent_entity service = service event = `UPDATE` activity = zcl_acap_access=>activity-change
            where  = zcl_acap_query=>where_key( entity = parent_entity keys = resource-keys ) ).
        ENDIF.
        NEW zcl_acap_delta( service = service writer = bulk )->apply( entity      = entity
                                                                      items       = changes->get( `value` )
                                                                      composition = composition
                                                                      parent      = parent_entity
                                                                      parent_row  = owner_row ).
        bulk->check_asserts( of_list = abap_true ).
        IF notes->header_value( ) IS NOT INITIAL.
          APPEND VALUE #( name = `sap-messages` value = notes->header_value( ) ) TO result-headers.
        ENDIF.
        result-status = 204.
        RETURN.
      ENDIF.
    ENDIF.
    IF method <> `POST` AND single = abap_false AND property_call = abap_false.
      result = not_allowed( message = |{ method } goes to a single entity| version = version ).
      RETURN.
    ENDIF.

    DATA(conditions) = VALUE zcl_acap_condition=>ty_request(
      if_match            = hdr( call = call name = `if-match` )
      if_none_match       = hdr( call = call name = `if-none-match` )
      if_unmodified_since = hdr( call = call name = `if-unmodified-since` ) ).
    DATA(messages) = NEW zcl_acap_messages( ).

    " with drafts there are two things to write: the active entity, or the draft, which is an entity of its own to
    " the writer. The answer is read from the service itself
    DATA(shown_entity) = entity.
    DATA(parent_keys) = resource-keys.
    DATA(written) = REF #( service ).
    DATA(is_draft) = abap_false.
    DATA draft TYPE REF TO zcl_acap_draft.
    DATA draft_uuid TYPE zacap_draft_adm-draftuuid.
    DATA payload TYPE REF TO zif_axp_json_node.
    DATA sent TYPE string_table.
    DATA parent_row TYPE REF TO data.
    IF line_exists( service-entities[ internal = abap_true ] ).
      draft = NEW #( service = service handlers = handlers request = request access = NEW zcl_acap_access( authority )
                     messages = messages numbers = numbers max_items = max_write_items ).
      written = REF #( draft->active ).
      IF entity-draft-root IS NOT INITIAL.
        IF property_call = abap_true.
          IF line_exists( entity-fields[ name = resource-property of_draft = abap_true ] ).
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `This property is read only` ).
          ENDIF.
          " a stream is checked when it is written
          sent = VALUE #( ( VALUE #( entity-fields[ name = resource-property ]-prop OPTIONAL ) ) ).
        ELSEIF method <> `DELETE`.
          payload = body_of( call ).
        ENDIF.
        is_draft = COND #( WHEN through = abap_true THEN zcl_acap_draft_model=>is_draft( parent_keys )
                           WHEN has_key = abap_true THEN zcl_acap_draft_model=>is_draft( keys )
                           WHEN payload->has( `IsActiveEntity` ) = abap_false THEN abap_true
                           ELSE xsdbool( payload->get( `IsActiveEntity` )->as_boolean( ) = abap_false ) ).
        IF through = abap_false AND entity-name <> entity-draft-root AND ( has_key = abap_false OR is_draft = abap_false ).
          RAISE EXCEPTION NEW zcx_axp_http_error( status  = 422
                                                 code    = `DRAFT_MODIFICATION_ONLY_VIA_ROOT`
                                                 message = |{ entity-name } can only be changed through { entity-draft-root }| ).
        ENDIF.
        IF resource-nav_has_key = abap_true AND zcl_acap_draft_model=>is_draft( keys ) <> is_draft.
          RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |{ entity-name } does not belong to { parent_entity-name }| ).
        ENDIF.
        IF payload IS BOUND.
          zcl_acap_draft=>strip( payload ).
          sent = payload->names( ).
        ENDIF.
        IF is_draft = abap_true.
          written = REF #( draft->drafts ).
          IF through = abap_true.
            draft_uuid = draft->open( entity = parent_entity keys = parent_keys ).
          ELSEIF has_key = abap_true.
            draft_uuid = draft->open( entity = entity keys = keys ).
          ELSE.
            parent_row = draft->begin( entity ).
            composition = zcl_acap_draft=>admin_link( ).
            ASSIGN parent_row->('DRAFTUUID') TO FIELD-SYMBOL(<new_uuid>).
            draft_uuid = <new_uuid>.
          ENDIF.
          IF through = abap_true OR has_key = abap_true.
            draft->check_allowed( entity = entity
                                  keys   = keys
                                  event  = SWITCH #( method WHEN `POST` THEN zif_acap_handler=>event-create
                                                            WHEN `DELETE` THEN zif_acap_handler=>event-delete
                                                            ELSE zif_acap_handler=>event-update ) ).
          ENDIF.
        ELSEIF through = abap_true OR has_key = abap_true.
          draft->check_active( entity = COND #( WHEN through = abap_true THEN parent_entity ELSE entity )
                               keys   = COND #( WHEN through = abap_true THEN parent_keys ELSE keys )
                               delete = xsdbool( method = `DELETE` ) ).
        ENDIF.
        keys = zcl_acap_draft_model=>own_keys( keys ).
        parent_keys = zcl_acap_draft_model=>own_keys( parent_keys ).
      ENDIF.
      DATA(ending) = COND string( WHEN is_draft = abap_true THEN zcl_acap_draft_model=>suffix ).
      entity = written->entities[ name = entity-name && ending ].
      IF through = abap_true.
        parent_entity = written->entities[ name = parent_entity-name && ending ].
        composition = parent_entity-compositions[ name = resource-nav ].
      ENDIF.
    ENDIF.
    DATA(writer) = NEW zcl_acap_write( service = written->* handlers = handlers request = request
                                       access = NEW zcl_acap_access( authority ) messages = messages
                                       numbers = numbers max_items = max_write_items ).
    DATA(prefer) = to_lower( hdr( call = call name = `prefer` ) ).
    DATA(minimal) = xsdbool( find( val = prefer sub = `return=minimal` ) >= 0 ).
    DATA(representation) = xsdbool( find( val = prefer sub = `return=representation` ) >= 0 ).
    DATA outcome TYPE zcl_acap_write=>ty_outcome.

    IF property_call = abap_true.
      DATA(raw) = xsdbool( line_exists( entity-streams[ name = resource-property ] )
                           OR ( resource-raw_value = abap_true
                                AND entity-fields[ name = resource-property ]-edm = `Edm.Binary` ) ).
      DATA bytes TYPE xstring.
      IF raw = abap_true AND method = `PUT`.
        bytes = COND #( WHEN call-direct = abap_true THEN request->body_binary( ) ELSE call-bytes ).
        zcl_acap_media=>check_upload( content = bytes max_size = max_media_size ).
      ENDIF.
      outcome = writer->update( entity     = entity
                                keys       = keys
                                body       = property_body( entity = entity resource = resource call = call
                                                            raw = raw data = bytes )
                                replace    = abap_false
                                conditions = conditions ).
      writer->check_asserts( ).
      IF is_draft = abap_true.
        draft->verify( uuid = draft_uuid entity = shown_entity row = outcome-row names = sent ).
      ENDIF.
      IF outcome-etag IS NOT INITIAL.
        APPEND VALUE #( name = `etag` value = outcome-etag ) TO result-headers.
      ENDIF.
      IF messages->header_value( ) IS NOT INITIAL.
        APPEND VALUE #( name = `sap-messages` value = messages->header_value( ) ) TO result-headers.
      ENDIF.
      result-status = 204.
      RETURN.
    ENDIF.

    IF through = abap_true.
      parent_row = writer->fetch( entity = parent_entity keys = parent_keys streams = abap_false ).
      IF parent_row IS NOT BOUND.
        RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No { parent_entity-name } with this key| ).
      ENDIF.
      NEW zcl_acap_access( authority )->check_row(
        entity = parent_entity service = written->* event = `UPDATE` activity = zcl_acap_access=>activity-change
        where  = zcl_acap_query=>where_key( entity = parent_entity keys = parent_keys ) ).
      IF to_one = abap_true.
        keys = writer->one_keys( parent = parent_entity composition = composition parent_row = parent_row ).
        IF method <> `DELETE` AND writer->fetch( entity = entity keys = keys streams = abap_false ) IS NOT BOUND.
          " an If-Match says the client meant an entity that exists
          zcl_acap_condition=>check( conditions = conditions exists = abap_false ).
          method = `POST`.
        ENDIF.
      ENDIF.
      IF method <> `POST`.
        writer->check_child( parent = parent_entity composition = composition parent_row = parent_row
                             child = entity child_keys = keys ).
      ENDIF.
    ENDIF.

    CASE method.
      WHEN `DELETE`.
        IF is_draft = abap_false.
          writer->delete( entity = entity keys = keys conditions = conditions ).
        ELSEIF draft->discard( uuid = draft_uuid entity = shown_entity keys = keys conditions = conditions ) = abap_false.
          writer->delete( entity = entity keys = keys conditions = conditions ).
          draft->discarded( uuid = draft_uuid entity = shown_entity keys = keys ).
        ENDIF.
        result-status = 204.
        IF messages->header_value( ) IS NOT INITIAL.
          APPEND VALUE #( name = `sap-messages` value = messages->header_value( ) ) TO result-headers.
        ENDIF.
        RETURN.
      WHEN `POST`.
        " the collection exists and has no ETag: * matches it, a tag does not
        IF to_one = abap_false.
          zcl_acap_condition=>check( conditions = conditions exists = abap_true ).
        ENDIF.
        outcome = writer->create( entity      = entity
                                  body        = COND #( WHEN payload IS BOUND THEN payload
                                                        ELSE body_of( call ) )
                                  composition = composition
                                  parent      = parent_entity
                                  parent_row  = parent_row ).
        IF is_draft = abap_false AND through = abap_false AND shown_entity-draft-root IS NOT INITIAL.
          draft->check_active( entity = shown_entity keys = outcome-keys ).
        ENDIF.
      WHEN `PATCH` OR `PUT`.
        outcome = writer->update( entity     = entity
                                  keys       = keys
                                  body       = COND #( WHEN payload IS BOUND THEN payload
                                                       ELSE body_of( call ) )
                                  replace    = xsdbool( method = `PUT` )
                                  conditions = conditions ).
    ENDCASE.
    writer->check_asserts( ).
    IF is_draft = abap_true.
      draft->verify( uuid = draft_uuid entity = shown_entity row = outcome-row names = sent ).
    ENDIF.
    " from here on it is about the answer
    entity = shown_entity.
    outcome-keys = zcl_acap_draft_model=>flagged( entity = entity keys = outcome-keys active = xsdbool( is_draft = abap_false ) ).

    DATA(location) = call-base_url && `/` && entity-name
                  && zcl_acap_query=>key_text( entity = entity keys = outcome-keys ).
    IF outcome-etag IS NOT INITIAL.
      APPEND VALUE #( name = `etag` value = outcome-etag ) TO result-headers.
    ENDIF.
    IF messages->header_value( ) IS NOT INITIAL.
      APPEND VALUE #( name = `sap-messages` value = messages->header_value( ) ) TO result-headers.
    ENDIF.
    IF outcome-status = 201.
      APPEND VALUE #( name = `location` value = location ) TO result-headers.
    ENDIF.
    DATA(modified) = zcl_acap_condition=>http_date(
      zcl_acap_condition=>changed_of( field = entity-changed_at row = outcome-row->* ) ).
    IF modified IS NOT INITIAL.
      APPEND VALUE #( name = `last-modified` value = modified ) TO result-headers.
    ENDIF.
    IF minimal = abap_true AND representation = abap_false.
      APPEND VALUE #( name = `preference-applied` value = `return=minimal` ) TO result-headers.
      APPEND VALUE #( name = `odata-entityid` value = location ) TO result-headers.
      result-status = 204.
      RETURN.
    ENDIF.

    " a user who may write a row but not read it, or no longer, gets no representation: the read below says so
    " itself, so that a restricted entity costs no query of its own here
    IF entity-restrictions IS NOT INITIAL.
      TRY.
          NEW zcl_acap_access( authority )->condition( entity ).
        CATCH zcx_axp_http_error.
          result-status = 204.
          RETURN.
      ENDTRY.
    ENDIF.

    " the entity as it reads now: the same JSON a GET gives
    TRY.
        DATA(response) = NEW zcl_acap_read( max_page_size = max_page_size access = NEW zcl_acap_access( authority )
                                        handlers = handlers request = request max_expand_total = max_expand_total )->read(
                       service  = service
                       resource = VALUE #( entity = entity-name has_key = abap_true keys = outcome-keys depth = 1 )
                       options  = zcl_acap_url=>parse_query( query_string = call-query entity = entity service = service
                                                             odata_401 = xsdbool( version <> `4.0` ) )
                       ieee754  = ieee754 ).
      CATCH zcx_axp_http_error INTO DATA(unread).
        IF entity-restrictions IS INITIAL OR unread->status <> 404.
          RAISE EXCEPTION unread.
        ENDIF.
        result-status = 204.
        RETURN.
    ENDTRY.
    IF representation = abap_true.
      APPEND VALUE #( name = `preference-applied` value = `return=representation` ) TO result-headers.
    ENDIF.
    APPEND VALUE #( name = `content-type` value = response-content_type ) TO result-headers.
    result-status = outcome-status.
    result-body = response-body.
  ENDMETHOD.


  METHOD get_model.
    IF loaded = abap_false.
      model = zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( zif_acap_service~define( ) )
                                     reader      = reader ).
      loaded = abap_true.
    ENDIF.
    result = model.
  ENDMETHOD.


  METHOD if_oo_adt_classrun~main.
    DATA(name) = substring_after( val = cl_abap_classdescr=>get_class_name( me ) sub = `\CLASS=` ).
    TRY.
        DATA(service) = get_model( ).
        " the content of the vocabulary annotations is checked by $metadata only
        zcl_acap_csdl=>metadata( service ).
      CATCH zcx_acap_declaration INTO DATA(error).
        out->write( |{ name }: the declaration is wrong| ).
        out->write( error->get_text( ) ).
        DATA(lines) = zif_acap_service~define( ).
        IF line_exists( lines[ error->line ] ).
          out->write( |  { condense( lines[ error->line ] ) }| ).
        ENDIF.
        RETURN.
    ENDTRY.
    DATA(entities) = REDUCE i( INIT n = 0 FOR entity IN service-entities WHERE ( internal = abap_false ) NEXT n = n + 1 ).
    DATA(operations) = REDUCE i( INIT n = 0 FOR operation IN service-operations WHERE ( of_draft = abap_false ) NEXT n = n + 1 ).
    out->write( |{ name }: the declaration is correct. Entities: { entities }, actions and functions: { operations }| ).
  ENDMETHOD.


  METHOD check_versions.
    DATA(maximum) = hdr( call = call name = `odata-maxversion` ).
    IF maximum IS NOT INITIAL.
      IF NOT matches( val = maximum pcre = `[0-9]+(\.[0-9]+)?` ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |OData-MaxVersion { maximum } is not a version| ).
      ENDIF.
      IF CONV decfloat34( maximum ) < 4.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                               code    = `NOT_IMPLEMENTED`
                                               message = |This service speaks OData 4.0; OData-MaxVersion is { maximum }| ).
      ENDIF.
    ENDIF.
    DATA(requested) = hdr( call = call name = `odata-version` ).
    IF requested IS NOT INITIAL.
      IF NOT matches( val = requested pcre = `[0-9]+(\.[0-9]+)?` ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |OData-Version { requested } is not a version| ).
      ENDIF.
      IF CONV decfloat34( requested ) > CONV decfloat34( `4.02` ) OR CONV decfloat34( requested ) < 4.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                               code    = `NOT_IMPLEMENTED`
                                               message = |OData-Version { requested } is not supported; use 4.0, 4.01 or 4.02| ).
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD zif_axp_handler~handle.
    res->set( name = `odata-version` value = negotiated( req->header( `odata-maxversion` ) ) ).
    " no cache between here and the client may answer in place of the service
    res->set( name = `cache-control` value = `no-cache` ).
    " translated texts: the same URL and ETag have another body in another language
    res->set( name = `vary` value = `OData-MaxVersion, Accept-Language` ).
    DATA(method) = req->get_method( ).
    DATA(path) = condense( val = replace( val = req->get_path( ) sub = `%24` with = `$` occ = 0 ) del = `/` ).
    IF path = `$batch`.
      IF method <> `POST`.
        res->set( name = `allow` value = `POST` ).
        RAISE EXCEPTION zcx_axp_http_error=>method_not_allowed( message = |{ method } is not allowed on $batch| ).
      ENDIF.
      DATA(batch) = NEW zcl_acap_batch( service = me max_response = max_batch_response ).
      " the parts share one look at the log switch
      in_batch = abap_true.
      CLEAR switch_read.
      DATA(result) = batch->run( content_type = req->header( `content-type` )
                                 body         = req->body_text( )
                                 prefer       = req->header( `prefer` )
                                 base_url     = req->get_base_url( )
                                 request      = req ).
      in_batch = abap_false.
      IF result-applied IS NOT INITIAL.
        res->set( name = `preference-applied` value = result-applied ).
      ENDIF.
      res->set( name = `content-type` value = result-content_type ).
      res->status( 200 )->send( result-body ).
      RETURN.
    ENDIF.

    " the body is read later: an upload is bytes, not text
    DATA(call) = VALUE zif_acap_exec=>ty_call(
      method   = method
      path     = req->get_path( )
      query    = substring_after( val = req->get_original_url( ) sub = `?` )
      base_url = req->get_base_url( )
      direct   = abap_true ).
    LOOP AT VALUE string_table( ( `odata-version` ) ( `odata-maxversion` ) ( `accept` ) ( `prefer` ) ( `if-match` )
                                ( `if-none-match` ) ( `if-unmodified-since` ) ( `content-type` ) ( `accept-language` )
                                ( `range` ) ( `if-range` ) ) INTO DATA(name).
      DATA(value) = req->header( name ).
      IF value IS NOT INITIAL.
        APPEND VALUE #( name = name value = value ) TO call-headers.
      ENDIF.
    ENDLOOP.

    TRY.
        DATA(reply) = zif_acap_exec~execute( call = call request = req ).
      CATCH zcx_axp_http_error INTO DATA(refused).
        " a draft that could not be activated keeps the reasons, and nothing else of the request
        IF zcl_acap_draft=>has_pending( ) = abap_true.
          ROLLBACK WORK.
          IF zcl_acap_draft=>store_pending( ) = abap_true.
            COMMIT WORK.
          ENDIF.
        ENDIF.
        RAISE EXCEPTION refused.
    ENDTRY.
    LOOP AT reply-headers INTO DATA(header).
      IF header-name = `content-type`.
        res->type( header-value ).
      ELSE.
        res->set( name = header-name value = header-value ).
      ENDIF.
    ENDLOOP.
    IF reply-data IS NOT INITIAL.
      res->status( reply-status )->send_binary( reply-data ).
    ELSEIF reply-body IS INITIAL.
      res->status( reply-status )->end( ).
    ELSE.
      res->status( reply-status )->send( reply-body ).
    ENDIF.
  ENDMETHOD.


  METHOD cut_range.
    APPEND VALUE #( name = `accept-ranges` value = `bytes` ) TO reply-headers.
    DATA(wanted) = condense( val = hdr( call = call name = `range` ) del = ` ` ).
    DATA(if_range) = hdr( call = call name = `if-range` ).
    " several ranges, another unit, or a copy that is out of date: the whole content, as HTTP allows
    IF wanted IS INITIAL OR ( if_range IS NOT INITIAL AND if_range <> etag ).
      RETURN.
    ENDIF.
    FIND PCRE `^bytes=(\d{0,9})-(\d{0,9})$` IN wanted SUBMATCHES DATA(first) DATA(last).
    IF sy-subrc <> 0 OR ( first IS INITIAL AND last IS INITIAL ).
      RETURN.
    ENDIF.
    DATA(size) = xstrlen( reply-data ).
    DATA(from) = 0.
    DATA(to) = size - 1.
    IF first IS INITIAL.
      " the last n bytes
      from = nmax( val1 = 0 val2 = size - CONV i( last ) ).
    ELSE.
      from = first.
      IF last IS NOT INITIAL.
        to = nmin( val1 = to val2 = CONV i( last ) ).
      ENDIF.
    ENDIF.
    IF last IS NOT INITIAL AND first IS NOT INITIAL AND CONV i( last ) < CONV i( first ).
      RETURN.
    ENDIF.
    IF from > size - 1.
      reply-status = 416.
      APPEND VALUE #( name = `content-range` value = |bytes */{ size }| ) TO reply-headers.
      CLEAR reply-data.
      RETURN.
    ENDIF.
    DATA(length) = to - from + 1.
    reply-data = reply-data+from(length).
    reply-status = 206.
    APPEND VALUE #( name = `content-range` value = |bytes { from }-{ to }/{ size }| ) TO reply-headers.
  ENDMETHOD.


  METHOD zif_acap_exec~execute.
    IF nested = abap_true.
      result = run_call( call = call request = request ).
      RETURN.
    ENDIF.
    " a call of ZCL_ACAP_CLIENT is part of the request that makes it
    IF zcl_acap_client=>depth > 0.
      result = logged( call = call request = request ).
      RETURN.
    ENDIF.
    zcl_acap_client=>take_failure( ).
    zcl_acap_source=>forget_drafts( ).
    " a job in the background has the header of the call that queued it only
    DATA(language) = hdr( call = call name = `accept-language` ).
    IF language IS INITIAL AND request IS BOUND.
      language = request->header( `accept-language` ).
    ENDIF.
    zcl_acap_source=>set_language( language ).
    TRY.
        result = logged( call = call request = request ).
      CATCH zcx_axp_http_error INTO DATA(error).
        zcl_acap_client=>take_failure( ).
        RAISE EXCEPTION error.
    ENDTRY.
    " an inner write failed half way and was caught: none of the request may be kept
    DATA(broken) = zcl_acap_client=>take_failure( ).
    IF broken IS BOUND AND result-status < 400.
      RAISE EXCEPTION broken.
    ENDIF.
  ENDMETHOD.


  METHOD logged.
    " the log switch is read once per request: off is the default, then nothing else happens
    DATA(request_log) = NEW zcl_acap_log( ).
    IF in_batch = abap_false OR switch_read = abap_false.
      switch_level = request_log->configured( user = |{ sy-uname }| endpoint = call-base_url ).
      switch_read = abap_true.
    ENDIF.
    DATA(configured) = switch_level.
    IF configured = zcl_acap_log=>level-off.
      result = run_call( call = call request = request ).
      RETURN.
    ENDIF.
    DATA(started) = utclong_current( ).
    TRY.
        result = run_call( call = call request = request ).
      CATCH zcx_axp_http_error INTO DATA(refused).
        IF zcl_acap_log=>is_wanted( configured = configured status = refused->status ) = abap_true.
          request_log->write( method = call-method path = call-path status = refused->status
                              millis = CONV i( utclong_diff( high = utclong_current( ) low = started ) * 1000 )
                              user = |{ sy-uname }| text = refused->message ).
        ENDIF.
        RAISE EXCEPTION refused.
    ENDTRY.
    IF zcl_acap_log=>is_wanted( configured = configured status = result-status ) = abap_true.
      request_log->write( method = call-method path = call-path status = result-status
                          millis = CONV i( utclong_diff( high = utclong_current( ) low = started ) * 1000 ) user = |{ sy-uname }| ).
    ENDIF.
  ENDMETHOD.


  METHOD store.
    IF async_store IS NOT BOUND.
      async_store = NEW zcl_acap_async_store( ).
    ENDIF.
    result = async_store.
  ENDMETHOD.


  METHOD monitor_url.
    " the service root: the full path of this request without the segments that the service saw
    DATA(uri) = substring_before( val = request->header( `~request_uri` ) && `?` sub = `?` ).
    IF uri IS INITIAL.
      uri = call-base_url && `/` && condense( val = call-path del = `/` ).
    ENDIF.
    SPLIT condense( val = call-path del = `/` ) AT `/` INTO TABLE DATA(segments).
    uri = replace( val = uri pcre = `/+$` with = `` ).
    DO lines( segments ) TIMES.
      uri = replace( val = uri pcre = `/[^/]*$` with = `` ).
    ENDDO.
    result = |{ uri }/$async/{ id }|.
    DATA(client) = match( val = call-query pcre = `(^|&)sap-client=[0-9]{3}` ).
    IF client IS NOT INITIAL.
      result = result && `?` && replace( val = client pcre = `^&` with = `` ).
    ENDIF.
  ENDMETHOD.


  METHOD queue.
    DATA id TYPE string.
    TRY.
        id = to_lower( cl_system_uuid=>create_uuid_c32_static( ) ).
      CATCH cx_uuid_error INTO DATA(error).
        RAISE EXCEPTION zcx_axp_http_error=>internal( message = error->get_text( ) ).
    ENDTRY.
    DATA(job) = VALUE zif_acap_async_store=>ty_job(
      id            = id
      owner         = sy-uname
      state         = zif_acap_async_store=>state-queued
      service_class = cl_abap_classdescr=>get_class_name( me )
      call          = call ).
    " the background run does the work itself, as a request of a $batch does
    job-call-direct = abap_false.
    store( )->queue( job ).
    result = VALUE #( status  = 202
                      headers = VALUE #( ( name = `odata-version` value = negotiated( hdr( call = call name = `odata-maxversion` ) ) )
                                         ( name = `location` value = monitor_url( call = call request = request id = id ) )
                                         ( name = `retry-after` value = `2` )
                                         ( name = `preference-applied` value = `respond-async` ) ) ).
  ENDMETHOD.


  METHOD monitor.
    DATA(job) = store( )->read( id ).
    " the job of another user is not there for this one
    IF job-id IS INITIAL OR job-owner <> sy-uname.
      RAISE EXCEPTION zcx_axp_http_error=>not_found( message = `There is no such request` ).
    ENDIF.
    DATA(version) = negotiated( hdr( call = call name = `odata-maxversion` ) ).
    CASE call-method.
      WHEN `DELETE`.
        IF job-state = zif_acap_async_store=>state-running.
          RAISE EXCEPTION NEW zcx_axp_http_error( status  = 409
                                                 code    = `CONFLICT`
                                                 message = `The request is running and cannot be cancelled` ).
        ENDIF.
        store( )->remove( id ).
        result = VALUE #( status = 204 headers = VALUE #( ( name = `odata-version` value = version ) ) ).
      WHEN `GET` OR `HEAD`.
        IF job-state <> zif_acap_async_store=>state-done.
          result = VALUE #( status  = 202
                            headers = VALUE #( ( name = `odata-version` value = version )
                                               ( name = `location` value = monitor_url( call = call request = request id = id ) )
                                               ( name = `retry-after` value = `2` ) ) ).
          RETURN.
        ENDIF.
        " the answer of the request as an HTTP message
        DATA(crlf) = cl_abap_char_utilities=>cr_lf.
        DATA(message) = |HTTP/1.1 { job-reply-status } { zcl_acap_batch=>status_text( job-reply-status ) }{ crlf }|.
        LOOP AT job-reply-headers INTO DATA(header).
          message = message && |{ header-name }: { header-value }{ crlf }|.
        ENDLOOP.
        message = message && crlf && job-reply-body.
        result = VALUE #( status  = 200
                          headers = VALUE #( ( name = `odata-version` value = version )
                                             ( name = `asyncresult` value = |{ job-reply-status }| )
                                             ( name = `content-type` value = `application/http` ) )
                          body    = COND #( WHEN call-method = `GET` THEN message ) ).
      WHEN OTHERS.
        result = not_allowed( message = |{ call-method } is not allowed on a status monitor| version = version
                              allow = `GET, HEAD, DELETE` ).
    ENDCASE.
  ENDMETHOD.


  METHOD folder_of.
    " ~request_uri is the platform's full path, with the part before the service that AXP does not pass on.
    " Without it (a fake request) the link stays relative
    DATA(uri) = substring_before( val = request->header( `~request_uri` ) && `?` sub = `?` ).
    IF uri IS INITIAL.
      RETURN.
    ENDIF.
    IF call-direct = abap_true.
      result = replace( val = uri pcre = `[^/]*/*(\$|%24)query/*$` with = `` case = abap_false ).
    ELSE.
      " a request inside a $batch: the service root from the batch URL, then the path of the request
      DATA(folder) = replace( val = replace( val = call-path pcre = `[^/]*/*$` with = `` ) pcre = `^/+` with = `` ).
      result = replace( val = uri pcre = `(\$|%24)batch/*$` with = `` case = abap_false )
            && escape( val = folder format = cl_abap_format=>e_uri ).
    ENDIF.
  ENDMETHOD.


  METHOD run_call.
    check_versions( call ).
    DATA(resolved) = call.
    zcl_acap_url=>resolve_aliases( CHANGING path = resolved-path query = resolved-query ).
    IF resolved-query <> call-query.
      result = run_call( call = resolved request = request ).
      RETURN.
    ENDIF.

    " query options in the body: POST .../$query, or the QUERY method. Both are a GET from here on
    DATA(target) = condense( val = replace( val = call-path sub = `%24` with = `$` occ = 0 ) del = `/` ).
    DATA(to_query) = xsdbool( target = `$query` OR target CP `*/$query` ).
    IF to_query = abap_true OR call-method = `QUERY`.
      IF to_query = abap_true AND call-method <> `POST`.
        result = not_allowed( message = `$query takes POST` version = negotiated( hdr( call = call name = `odata-maxversion` ) )
                              allow = `POST` ).
        RETURN.
      ENDIF.
      DATA(in_body) = zcl_acap_query_body=>as_query(
        content_type = hdr( call = call name = `content-type` )
        body         = COND #( WHEN call-direct = abap_true THEN request->body_text( ) ELSE call-body ) ).
      DATA(read) = call.
      read-method = `GET`.
      read-path = replace( val = replace( val = call-path sub = `%24` with = `$` occ = 0 ) pcre = `\$query/*$` with = `` ).
      read-query = call-query && COND string( WHEN call-query IS NOT INITIAL AND in_body IS NOT INITIAL THEN `&` ) && in_body.
      CLEAR read-body.
      result = run_call( call = read request = request ).
      " links in the answer are written for the URL without $query: one level more for the context, and the
      " next link with the full path, because it is a GET of another URL than the one that was called
      IF to_query = abap_true.
        result-body = replace( val = result-body sub = `@odata.context":"` with = `@odata.context":"../` occ = 0 ).
        result-body = replace( val = result-body sub = `@odata.nextLink":"`
                               with = |@odata.nextLink":"{ folder_of( call = read request = request ) }| occ = 0 ).
      ENDIF.
      RETURN.
    ENDIF.
    TRY.
        DATA(service) = get_model( ).
      CATCH zcx_acap_declaration INTO DATA(error).
        RAISE EXCEPTION zcx_axp_http_error=>internal( message = |The service declaration is wrong: { error->get_text( ) }| ).
    ENDTRY.
    " as in CAP, @requires of the service also protects $metadata and the service document
    DATA(access) = NEW zcl_acap_access( authority ).
    access->require( requires = service-requires what = service-name ).

    " the path below the mount point, without slashes at both ends
    DATA(path) = condense( val = replace( val = call-path sub = `%24` with = `$` occ = 0 ) del = `/` ).
    DATA(method) = call-method.
    DATA(version) = negotiated( hdr( call = call name = `odata-maxversion` ) ).
    result-headers = VALUE #( ( name = `odata-version` value = version ) ).

    IF path = `` OR path = `$metadata`.
      IF method <> `GET` AND method <> `HEAD`.
        result = not_allowed( message = |{ method } is not allowed here| version = version ).
        RETURN.
      ENDIF.
      " $metadata as CSDL XML or JSON: $format decides; without it, an Accept that wants JSON and no XML gives JSON
      DATA(wanted_type) = to_lower( hdr( call = call name = `accept` ) ).
      DATA(format) = ``.
      SPLIT call-query AT `&` INTO TABLE DATA(query_parts).
      LOOP AT query_parts INTO DATA(query_part).
        query_part = to_lower( replace( val = replace( val = query_part sub = `%24` with = `$` ) sub = `%2F` with = `/` occ = 0 ) ).
        IF query_part CP `$format=*`.
          format = substring_after( val = query_part sub = `=` ).
        ENDIF.
      ENDLOOP.
      DATA(known) = xsdbool( format IS INITIAL OR matches( val = format pcre = `(application/)?json.*` )
                             OR ( path = `$metadata` AND matches( val = format pcre = `(application/)?xml.*` ) ) ).
      IF known = abap_false.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 406
                                               code    = `NOT_ACCEPTABLE`
                                               message = |$format { format } is not available here| ).
      ENDIF.
      DATA(as_json) = xsdbool( path = `$metadata`
                               AND ( find( val = format sub = `json` ) >= 0
                                     OR ( format IS INITIAL AND find( val = wanted_type sub = `json` ) >= 0
                                          AND find( val = wanted_type sub = `xml` ) < 0 ) ) ).
      TRY.
          DATA(document) = COND string( WHEN path = `` THEN zcl_acap_csdl=>service_document( service )
                                        WHEN as_json = abap_true THEN zcl_acap_csdl=>metadata_json( service )
                                        ELSE zcl_acap_csdl=>metadata( service ) ).
        CATCH zcx_acap_declaration INTO error.
          " the annotations of the UI vocabulary are checked here only
          RAISE EXCEPTION zcx_axp_http_error=>internal( message = |The service declaration is wrong: { error->get_text( ) }| ).
      ENDTRY.
      " the tag comes from the text, so whatever changes the document changes the tag
      DATA(document_tag) = zcl_acap_condition=>tag_of_text( document ).
      IF document_tag IS NOT INITIAL.
        APPEND VALUE #( name = `etag` value = document_tag ) TO result-headers.
      ENDIF.
      " also with 304: the server would add text/html, which a cache may take over for its copy
      APPEND VALUE #( name = `content-type`
                      value = COND #( WHEN path = `` OR as_json = abap_true THEN `application/json;odata.metadata=minimal`
                                      ELSE `application/xml` ) ) TO result-headers.
      DATA(known_tag) = hdr( call = call name = `if-none-match` ).
      IF known_tag IS NOT INITIAL AND zcl_acap_condition=>matches_tag( header = known_tag tag = document_tag ) = abap_true.
        result-status = 304.
        RETURN.
      ENDIF.
      result-status = 200.
      IF method = `GET`.
        result-body = document.
      ENDIF.
      RETURN.
    ENDIF.

    " odata.metadata=none or full: the usual answer, changed afterwards
    DATA(plain) = call.
    DATA(level) = zcl_acap_control=>take_level( CHANGING call = plain ).
    IF level IS NOT INITIAL.
      result = run_call( call = plain request = request ).
      zcl_acap_control=>apply( EXPORTING level = level service = service call = plain CHANGING reply = result ).
      RETURN.
    ENDIF.
    " URLs that stand for other requests
    DATA(before) = nested.
    nested = abap_true.
    TRY.
        DATA(rewritten) = NEW zcl_acap_rewrite( exec = me service = service call = call request = request version = version
                                                max_items = max_write_items max_media = max_media_size )->run( ).
      CLEANUP.
        " whatever the error: a $batch goes on with the same object
        nested = before.
    ENDTRY.
    nested = before.
    IF rewritten-status > 0.
      result = rewritten.
      RETURN.
    ENDIF.

    " the status monitor of a request that runs in the background
    IF async = abap_true AND path CP `$async/*`.
      result = monitor( call = call request = request id = substring_after( val = path sub = `/` ) ).
      RETURN.
    ENDIF.

    " an entity set, an entity, a property or $count; unknown names are 404
    DATA(resource) = zcl_acap_url=>parse_path( path = call-path service = service ).
    " a singleton: the row is the first one of its table; without a row a read is 204, anything else 404
    READ TABLE service-entities INTO DATA(single) WITH KEY name = resource-entity singleton = abap_true.
    IF sy-subrc = 0.
      resource-keys = NEW zcl_acap_write( service = service handlers = handlers request = request )->first_keys( single ).
      IF resource-keys IS INITIAL.
        IF ( method = `GET` OR method = `HEAD` ) AND resource-nav IS INITIAL AND resource-property IS INITIAL
            AND resource-operation IS INITIAL.
          NEW zcl_acap_access( authority )->check( entity = single activity = zcl_acap_access=>activity-read ).
          result-status = 204.
          RETURN.
        ENDIF.
        RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |{ single-name } has no row| ).
      ENDIF.
    ENDIF.
    DATA(accept) = to_lower( hdr( call = call name = `accept` ) ).
    " raw bytes in or out: a stream, or the $value of a binary property
    DATA(raw) = abap_false.
    IF resource-property IS NOT INITIAL AND resource-operation IS INITIAL.
      DATA(owner) = service-entities[ name = resource-entity ].
      raw = xsdbool( line_exists( owner-streams[ name = resource-property ] )
                     OR ( resource-raw_value = abap_true AND owner-fields[ name = resource-property ]-edm = `Edm.Binary` ) ).
    ENDIF.
    IF raw = abap_true AND call-direct = abap_false AND call-binary = abap_false.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                             code    = `NOT_IMPLEMENTED`
                                             message = `Raw content is not available inside a multipart $batch; use a JSON $batch or send the request by itself` ).
    ENDIF.
    DATA(current) = call.
    IF call-direct = abap_true AND raw = abap_false AND ( method = `POST` OR method = `PATCH` OR method = `PUT` ).
      current-body = request->body_text( ).
    ENDIF.
    IF resource-operation IS NOT INITIAL.
      " before it is queued too: the client learns at once that it may not
      DATA(called) = service-operations[ name = resource-operation entity = resource-entity ].
      access->require( requires = called-requires
                       activity = COND #( WHEN called-is_function = abap_true THEN zcl_acap_access=>activity-read
                                          ELSE zcl_acap_access=>activity-change )
                       what     = called-name ).
    ENDIF.
    " an action of a request by itself may be run in the background, if the client asks for it
    IF resource-operation IS NOT INITIAL AND async = abap_true AND call-direct = abap_true
        AND method = COND string( WHEN called-is_function = abap_true THEN `GET` ELSE `POST` )
        AND find( val = to_lower( hdr( call = call name = `prefer` ) ) sub = `respond-async` ) >= 0.
      result = queue( call = current request = request ).
      RETURN.
    ENDIF.
    IF resource-operation IS NOT INITIAL.
      result = operate( call     = current
                        request  = request
                        service  = service
                        resource = resource
                        ieee754  = xsdbool( find( val = accept sub = `ieee754compatible=true` ) >= 0 ) ).
      RETURN.
    ENDIF.
    IF method <> `GET` AND method <> `HEAD`.
      IF method <> `POST` AND method <> `PATCH` AND method <> `PUT` AND method <> `DELETE`.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                               code    = `NOT_IMPLEMENTED`
                                               message = |{ method } is not implemented| ).
      ENDIF.
      result = write( call     = current
                      request  = request
                      service  = service
                      resource = resource
                      ieee754  = xsdbool( find( val = accept sub = `ieee754compatible=true` ) >= 0 ) ).
      RETURN.
    ENDIF.
    IF accept IS NOT INITIAL AND NOT matches( val = accept pcre = `.*(\*/\*|application/\*|application/json).*` )
        AND resource-count = abap_false AND resource-raw_value = abap_false AND raw = abap_false.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 406
                                             code    = `NOT_ACCEPTABLE`
                                             message = `Only application/json is available here` ).
    ENDIF.
    DATA(entity) = service-entities[ name = resource-entity ].
    IF resource-nav IS NOT INITIAL.
      " Orders('A')/Items: the query options are about the children
      DATA(nav_target) = COND string( WHEN line_exists( entity-associations[ name = resource-nav ] )
                                      THEN entity-associations[ name = resource-nav ]-target
                                      ELSE entity-collections[ name = resource-nav ]-target ).
      entity = service-entities[ name = nav_target ].
    ENDIF.
    DATA(options) = zcl_acap_url=>parse_query( query_string = call-query entity = entity service = service
                                               odata_401 = xsdbool( version <> `4.0` ) ).

    " Prefer: odata.maxpagesize=n
    DATA(page_size) = 0.
    DATA(prefer) = to_lower( hdr( call = call name = `prefer` ) ).
    IF matches( val = prefer pcre = `.*odata\.maxpagesize=[0-9]{1,6}.*` ).
      page_size = match( val = prefer pcre = `(?<=odata\.maxpagesize=)[0-9]{1,6}` ).
    ENDIF.

    DATA(response) = NEW zcl_acap_read( max_page_size = max_page_size access = NEW zcl_acap_access( authority )
                                        handlers = handlers request = request max_expand_total = max_expand_total )->read(
                       service   = service
                       resource  = resource
                       options   = options
                       ieee754   = xsdbool( find( val = accept sub = `ieee754compatible=true` ) >= 0 )
                       page_size = page_size
                       conditions = VALUE #( if_match            = hdr( call = call name = `if-match` )
                                             if_none_match       = hdr( call = call name = `if-none-match` )
                                             if_unmodified_since = hdr( call = call name = `if-unmodified-since` ) ) ).
    IF response-etag IS NOT INITIAL.
      APPEND VALUE #( name = `etag` value = response-etag ) TO result-headers.
    ENDIF.
    IF response-modified IS NOT INITIAL.
      " no-cache: a browser must not guess from the date that its copy is still fresh
      APPEND VALUE #( name = `last-modified` value = response-modified ) TO result-headers.
      APPEND VALUE #( name = `cache-control` value = `no-cache` ) TO result-headers.
    ENDIF.
    result-status = response-status.
    IF response-status = 304.
      RETURN.
    ENDIF.
    IF response-applied IS NOT INITIAL.
      APPEND VALUE #( name = `preference-applied` value = response-applied ) TO result-headers.
    ENDIF.
    IF response-status = 204.
      RETURN.
    ENDIF.
    APPEND VALUE #( name = `content-type` value = response-content_type ) TO result-headers.
    IF response-data IS NOT INITIAL.
      APPEND VALUE #( name = `content-disposition` value = response-disposition ) TO result-headers.
      APPEND VALUE #( name = `x-content-type-options` value = `nosniff` ) TO result-headers.
    ENDIF.
    IF method = `GET`.
      result-body = response-body.
      result-data = response-data.
      IF response-data IS NOT INITIAL.
        cut_range( EXPORTING call = call etag = response-etag CHANGING reply = result ).
      ENDIF.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
