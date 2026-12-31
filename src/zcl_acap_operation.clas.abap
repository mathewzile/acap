CLASS zcl_acap_operation DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING service       TYPE zif_acap_model=>ty_service
                handlers      TYPE zif_acap_handler=>ty_registrations
                request       TYPE REF TO zif_axp_request
                access        TYPE REF TO zcl_acap_access OPTIONAL
                messages      TYPE REF TO zcl_acap_messages OPTIONAL
                "! draftActivate draws numbers and writes like any other request
                numbers       TYPE REF TO zif_acap_numbers OPTIONAL
                max_items     TYPE i DEFAULT 10000
                max_page_size TYPE i DEFAULT 1000
                version       TYPE string DEFAULT `4.0`
                ieee754       TYPE abap_bool DEFAULT abap_false.

    "! Runs the action or function the resource names: reads the parameters, calls the on handler,
    "! and answers with what the handler returned. It never commits (ADR-001).
    METHODS run
      IMPORTING call          TYPE zif_acap_exec=>ty_call
                resource      TYPE zif_acap_url=>ty_resource
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.

    "! 400 when the text is not a value of the type of the parameter
    CLASS-METHODS check_value
      IMPORTING param     TYPE zif_acap_model=>ty_param
                text      TYPE string
                is_string TYPE abap_bool
      RAISING   zcx_axp_http_error.

    "! A value of the result as JSON, by its OData type
    CLASS-METHODS json_value
      IMPORTING edm           TYPE string
                text          TYPE string
                ieee754       TYPE abap_bool
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA service TYPE zif_acap_model=>ty_service.
    DATA handlers TYPE zif_acap_handler=>ty_registrations.
    DATA request TYPE REF TO zif_axp_request.
    DATA access TYPE REF TO zcl_acap_access.
    DATA messages TYPE REF TO zcl_acap_messages.
    DATA max_page_size TYPE i.
    DATA numbers TYPE REF TO zif_acap_numbers.
    DATA max_items TYPE i.
    DATA version TYPE string.
    DATA ieee754 TYPE abap_bool.
    "! The operation is called on a draft
    DATA on_draft TYPE abap_bool.

    "! draftEdit, draftPrepare, draftActivate
    METHODS run_draft
      IMPORTING op            TYPE zif_acap_model=>ty_operation
                draft         TYPE REF TO zcl_acap_draft
                keys          TYPE zif_acap_url=>ty_keys
                call          TYPE zif_acap_exec=>ty_call
                preserve      TYPE abap_bool
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.

    METHODS action_args
      IMPORTING op            TYPE zif_acap_model=>ty_operation
                call          TYPE zif_acap_exec=>ty_call
      RETURNING VALUE(result) TYPE zcl_acap_context=>ty_param_values
      RAISING   zcx_axp_http_error.
    METHODS function_args
      IMPORTING op            TYPE zif_acap_model=>ty_operation
                text          TYPE string
      RETURNING VALUE(result) TYPE zcl_acap_context=>ty_param_values
      RAISING   zcx_axp_http_error.
    METHODS primitive_reply
      IMPORTING op            TYPE zif_acap_model=>ty_operation
                context       TYPE REF TO zcl_acap_context
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    "! What the handler gave as ABAP data
    METHODS data_reply
      IMPORTING op            TYPE zif_acap_model=>ty_operation
                context       TYPE REF TO zcl_acap_context
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    METHODS entity_reply
      IMPORTING op            TYPE zif_acap_model=>ty_operation
                context       TYPE REF TO zcl_acap_context
                call          TYPE zif_acap_exec=>ty_call
      RETURNING VALUE(result) TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.
    METHODS invalid
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_operation IMPLEMENTATION.

  METHOD constructor.
    me->service = service.
    me->handlers = handlers.
    me->request = request.
    me->access = COND #( WHEN access IS BOUND THEN access ELSE NEW zcl_acap_access( ) ).
    me->messages = COND #( WHEN messages IS BOUND THEN messages ELSE NEW zcl_acap_messages( ) ).
    me->max_page_size = max_page_size.
    me->numbers = numbers.
    me->max_items = max_items.
    me->version = version.
    me->ieee754 = ieee754.
  ENDMETHOD.


  METHOD invalid.
    result = zcx_axp_http_error=>bad_request( message = message ).
  ENDMETHOD.


  METHOD check_value.
    DATA(wrong) = abap_false.
    IF param-edm = `Edm.String` AND param-length > 0 AND strlen( text ) > param-length.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Parameter { param-name } is longer than { param-length } characters|
                                                       target  = param-name ).
    ENDIF.
    CASE param-edm.
      WHEN `Edm.String`.
        wrong = xsdbool( is_string = abap_false ).
      WHEN `Edm.Int32` OR `Edm.Int64`.
        wrong = xsdbool( is_string = abap_true OR NOT matches( val = text pcre = `-?[0-9]{1,18}` ) ).
        IF wrong = abap_false AND param-edm = `Edm.Int32`.
          wrong = xsdbool( abs( CONV int8( text ) ) > 2147483647 ).
        ENDIF.
      WHEN `Edm.Decimal` OR `Edm.Double`.
        wrong = xsdbool( NOT matches( val = text pcre = `-?[0-9]{1,30}(\.[0-9]{1,30})?` ) ).
      WHEN `Edm.Boolean`.
        wrong = xsdbool( is_string = abap_true OR ( text <> `true` AND text <> `false` ) ).
      WHEN `Edm.Date`.
        wrong = xsdbool( zcl_acap_body=>valid_date( text ) = abap_false ).
      WHEN `Edm.Guid`.
        wrong = xsdbool( NOT matches( val = text pcre = `[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}` ) ).
      WHEN `Edm.TimeOfDay`.
        wrong = xsdbool( NOT matches( val = text pcre = `[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?` ) ).
      WHEN `Edm.DateTimeOffset`.
        wrong = xsdbool( NOT matches( val = text
                         pcre = `[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?(Z|[+-][0-9]{2}:[0-9]{2})` ) ).
    ENDCASE.
    IF wrong = abap_true.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Parameter { param-name } must be a { substring_after( val = param-edm sub = `Edm.` ) }|
                                                       target  = param-name ).
    ENDIF.
  ENDMETHOD.


  METHOD json_value.
    CASE edm.
      WHEN `Edm.Int32` OR `Edm.Byte` OR `Edm.Int16`.
        IF NOT matches( val = text pcre = `-?[0-9]{1,18}` ).
          RAISE EXCEPTION zcx_axp_http_error=>internal( message = |The handler returned { text }, which is not a whole number| ).
        ENDIF.
        result = text.
      WHEN `Edm.Int64` OR `Edm.Decimal`.
        IF NOT matches( val = text pcre = `-?[0-9]{1,30}(\.[0-9]{1,30})?` ).
          RAISE EXCEPTION zcx_axp_http_error=>internal( message = |The handler returned { text }, which is not a number| ).
        ENDIF.
        result = COND #( WHEN ieee754 = abap_true THEN |"{ text }"| ELSE text ).
      WHEN `Edm.Double`.
        IF NOT matches( val = text pcre = `-?[0-9]{1,30}(\.[0-9]{1,30})?` ).
          RAISE EXCEPTION zcx_axp_http_error=>internal( message = |The handler returned { text }, which is not a number| ).
        ENDIF.
        result = text.
      WHEN `Edm.Boolean`.
        IF text <> `true` AND text <> `false`.
          RAISE EXCEPTION zcx_axp_http_error=>internal( message = |The handler returned { text }, which is not true or false| ).
        ENDIF.
        result = text.
      WHEN OTHERS.
        result = |"{ escape( val = text format = cl_abap_format=>e_json_string ) }"|.
    ENDCASE.
  ENDMETHOD.


  METHOD action_args.
    IF condense( call-body ) = ``.
      RETURN.
    ENDIF.
    DATA(content_type) = VALUE string( ).
    LOOP AT call-headers INTO DATA(header) WHERE name = `content-type`.
      content_type = header-value.
    ENDLOOP.
    DATA(body) = zcl_acap_body=>parse( content_type = content_type text = call-body ).
    LOOP AT body->names( ) INTO DATA(name).
      IF NOT line_exists( op-params[ name = name ] ).
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 400
                                                code    = `BAD_REQUEST`
                                                message = |{ op-name } has no parameter { name }|
                                                target  = name ).
      ENDIF.
    ENDLOOP.
    LOOP AT op-params INTO DATA(param).
      IF NOT body->has( param-name ).
        CONTINUE.
      ENDIF.
      DATA(node) = body->get( param-name ).
      IF node->get_kind( ) <> zif_axp_json_node=>kind-null AND ( param-many = abap_true OR param-structure IS NOT INITIAL ).
        zcl_acap_structure=>take( param = param node = node service = service path = param-name ).
        APPEND VALUE #( name = param-name value = node->stringify( ) node = node type = param ) TO result.
        CONTINUE.
      ENDIF.
      DATA(text) = ``.
      DATA(is_string) = abap_false.
      CASE node->get_kind( ).
        WHEN zif_axp_json_node=>kind-null.
          CONTINUE.
        WHEN zif_axp_json_node=>kind-string.
          text = node->as_string( ).
          is_string = abap_true.
        WHEN zif_axp_json_node=>kind-number.
          text = |{ node->as_number( ) }|.
        WHEN zif_axp_json_node=>kind-boolean.
          text = COND #( WHEN node->as_boolean( ) = abap_true THEN `true` ELSE `false` ).
        WHEN OTHERS.
          RAISE EXCEPTION NEW zcx_axp_http_error( status  = 400
                                                  code    = `BAD_REQUEST`
                                                  message = |Parameter { param-name } must be a single value|
                                                  target  = param-name ).
      ENDCASE.
      check_value( param = param text = text is_string = is_string ).
      APPEND VALUE #( name = param-name value = text node = node type = param ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD function_args.
    IF condense( text ) = ``.
      RETURN.
    ENDIF.
    LOOP AT zcl_acap_url=>split_top( text = text separator = `,` ) INTO DATA(item).
      item = condense( item ).
      DATA(eq) = find( val = item sub = `=` ).
      IF eq <= 0.
        RAISE EXCEPTION invalid( |Write the arguments of { op-name } as name=value| ).
      ENDIF.
      DATA(name) = condense( substring( val = item len = eq ) ).
      DATA(value) = condense( substring( val = item off = eq + 1 ) ).
      READ TABLE op-params INTO DATA(param) WITH KEY name = name.
      IF sy-subrc <> 0.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 400
                                                code    = `BAD_REQUEST`
                                                message = |{ op-name } has no parameter { name }|
                                                target  = name ).
      ENDIF.
      IF line_exists( result[ name = name ] ).
        RAISE EXCEPTION invalid( |Parameter { name } is given twice| ).
      ENDIF.
      DATA(is_string) = abap_false.
      IF strlen( value ) >= 2 AND substring( val = value len = 1 ) = `'` AND substring( val = value off = strlen( value ) - 1 len = 1 ) = `'`.
        value = replace( val = substring( val = value off = 1 len = strlen( value ) - 2 ) sub = `''` with = `'` occ = 0 ).
        is_string = abap_true.
      ENDIF.
      " an unquoted null is no value
      IF is_string = abap_false AND value = `null`.
        CONTINUE.
      ENDIF.
      DATA node TYPE REF TO zif_axp_json_node.
      IF param-many = abap_true OR param-structure IS NOT INITIAL.
        " JSON, mostly through an alias: Total(items=@i)?@i=[...]
        IF is_string = abap_true OR NOT ( value CP `[*` OR value CP `{*` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Parameter { name } must be JSON: { name }=@p with ?@p=...| target = name ).
        ENDIF.
        node = zcl_axp_json_tree=>parse( value ).
        zcl_acap_structure=>take( param = param node = node service = service path = name ).
      ELSE.
        check_value( param = param text = value is_string = is_string ).
        node = COND #( WHEN param-edm = `Edm.Boolean` THEN zcl_axp_json_tree=>boolean( xsdbool( value = `true` ) )
                       WHEN param-edm = `Edm.Int32` OR param-edm = `Edm.Int64` OR param-edm = `Edm.Decimal` OR param-edm = `Edm.Double`
                       THEN zcl_axp_json_tree=>number( CONV decfloat34( value ) )
                       ELSE zcl_axp_json_tree=>text( value ) ).
      ENDIF.
      APPEND VALUE #( name = name value = value node = node type = param ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD primitive_reply.
    DATA(values) = context->result_values.
    result-headers = VALUE #( ( name = `odata-version` value = version ) ).
    IF values IS INITIAL AND op-returns_many = abap_false.
      result-status = 204.
      RETURN.
    ENDIF.
    APPEND VALUE #( name = `content-type` value = `application/json;odata.metadata=minimal` ) TO result-headers.
    result-status = 200.
    IF op-returns_many = abap_true.
      DATA(items) = ``.
      LOOP AT values INTO DATA(value).
        items = items && COND string( WHEN items IS NOT INITIAL THEN `,` )
             && json_value( edm = op-returns_edm text = value ieee754 = ieee754 ).
      ENDLOOP.
      result-body = |\{"@odata.context":"$metadata#Collection({ op-returns_edm })","value":[{ items }]\}|.
    ELSE.
      result-body = |\{"@odata.context":"$metadata#{ op-returns_edm }","value":|
                 && json_value( edm = op-returns_edm text = values[ 1 ] ieee754 = ieee754 ) && `}`.
    ENDIF.
  ENDMETHOD.


  METHOD data_reply.
    result-headers = VALUE #( ( name = `odata-version` value = version ) ).
    IF context->result_data IS NOT BOUND AND op-returns_many = abap_false.
      result-status = 204.
      RETURN.
    ENDIF.
    DATA(shown) = COND string( WHEN context->result_data IS BOUND
                               THEN zcl_acap_structure=>json( param = op-result data = context->result_data->* service = service ieee754 = ieee754 )
                               ELSE `[]` ).
    DATA(type) = COND string( WHEN op-returns_entity IS NOT INITIAL
                              THEN op-returns_entity && COND string( WHEN op-returns_many = abap_false THEN `/$entity` )
                              ELSE COND string( WHEN op-result-structure IS INITIAL THEN op-returns_edm
                                                ELSE |{ service-name }.{ op-result-structure }| ) ).
    IF op-returns_many = abap_true AND op-returns_entity IS INITIAL.
      type = |Collection({ type })|.
    ENDIF.
    result-status = 200.
    APPEND VALUE #( name = `content-type` value = `application/json;odata.metadata=minimal` ) TO result-headers.
    result-body = |\{"@odata.context":"$metadata#{ type }",|
               && COND string( WHEN op-returns_many = abap_true OR op-result-structure IS INITIAL THEN |"value":{ shown }\}|
                               ELSE substring( val = shown off = 1 ) ).
  ENDMETHOD.


  METHOD entity_reply.
    DATA(target) = service-entities[ name = op-returns_entity ].
    DATA(lists) = context->result_keys.
    " an action on an entity that returns the same entity answers with the one it was called on
    IF lists IS INITIAL AND op-returns_many = abap_false AND context->bound_keys IS NOT INITIAL
        AND op-entity = op-returns_entity AND context->result_set = abap_false.
      APPEND zcl_acap_draft_model=>flagged( entity = target keys = context->bound_keys active = xsdbool( on_draft = abap_false ) ) TO lists.
    ENDIF.
    result-headers = VALUE #( ( name = `odata-version` value = version ) ).
    IF lists IS INITIAL AND op-returns_many = abap_false.
      result-status = 204.
      RETURN.
    ENDIF.
    DATA(reader) = NEW zcl_acap_read( max_page_size = max_page_size access = access handlers = handlers request = request ).
    DATA(options) = zcl_acap_url=>parse_query( query_string = call-query entity = target service = service
                                               odata_401 = xsdbool( version <> `4.0` ) ).
    DATA(items) = ``.
    LOOP AT lists INTO DATA(keys).
      " keys a handler gives without IsActiveEntity are those of an active entity
      keys = zcl_acap_draft_model=>flagged( entity = target keys = keys active = abap_true ).
      DATA(response) = reader->read( service  = service
                                     resource = VALUE #( entity = target-name has_key = abap_true keys = keys depth = 1 )
                                     options  = options
                                     ieee754  = ieee754 ).
      IF op-returns_many = abap_false.
        IF response-etag IS NOT INITIAL.
          APPEND VALUE #( name = `etag` value = response-etag ) TO result-headers.
        ENDIF.
        APPEND VALUE #( name = `content-type` value = response-content_type ) TO result-headers.
        result-status = 200.
        result-body = response-body.
        RETURN.
      ENDIF.
      items = items && COND string( WHEN items IS NOT INITIAL THEN `,` )
           && replace( val = response-body pcre = `^\{"@odata\.context":"[^"]*",?` with = `{` ).
    ENDLOOP.
    APPEND VALUE #( name = `content-type` value = `application/json;odata.metadata=minimal` ) TO result-headers.
    result-status = 200.
    result-body = |\{"@odata.context":"$metadata#{ target-name }","value":[{ items }]\}|.
  ENDMETHOD.


  METHOD run_draft.
    DATA(entity) = service-entities[ name = op-entity ].
    DATA(outcome) = draft->run( operation  = op-name
                                entity     = entity
                                keys       = keys
                                preserve   = preserve
                                conditions = VALUE #(
                                  if_match            = VALUE #( call-headers[ name = `if-match` ]-value OPTIONAL )
                                  if_none_match       = VALUE #( call-headers[ name = `if-none-match` ]-value OPTIONAL )
                                  if_unmodified_since = VALUE #( call-headers[ name = `if-unmodified-since` ]-value OPTIONAL ) ) ).
    DATA(context) = NEW zcl_acap_context( event = to_upper( op-name ) entity = entity request = request messages = messages ).
    context->set_result_keys( outcome-keys ).
    result = entity_reply( op = op context = context call = call ).
    result-status = outcome-status.
    IF outcome-status = 201.
      APPEND VALUE #( name  = `location`
                      value = call-base_url && `/` && entity-name && zcl_acap_query=>key_text( entity = entity keys = outcome-keys ) )
             TO result-headers.
    ENDIF.
    IF messages->header_value( ) IS NOT INITIAL.
      APPEND VALUE #( name = `sap-messages` value = messages->header_value( ) ) TO result-headers.
    ENDIF.
  ENDMETHOD.


  METHOD run.
    DATA(op) = service-operations[ name = resource-operation entity = resource-entity ].
    DATA(values) = COND zcl_acap_context=>ty_param_values( WHEN op-is_function = abap_true
                                                           THEN function_args( op = op text = resource-op_args )
                                                           ELSE action_args( op = op call = call ) ).
    LOOP AT op-params INTO DATA(param) WHERE mandatory = abap_true.
      IF VALUE #( values[ name = param-name ]-value OPTIONAL ) IS INITIAL.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ param-name } is required| target = param-name ).
      ENDIF.
    ENDLOOP.

    DATA(entity) = VALUE zif_acap_model=>ty_entity( ).
    DATA row TYPE REF TO data.
    DATA(own_keys) = zcl_acap_draft_model=>own_keys( resource-keys ).
    on_draft = zcl_acap_draft_model=>is_draft( resource-keys ).
    IF op-of_draft = abap_true OR on_draft = abap_true.
      DATA(draft) = NEW zcl_acap_draft( service = service handlers = handlers request = request access = access
                                        messages = messages numbers = numbers max_items = max_items ).
    ENDIF.
    IF op-of_draft = abap_true.
      result = run_draft( op = op draft = draft keys = resource-keys call = call
                          preserve = xsdbool( VALUE #( values[ name = `PreserveChanges` ]-value OPTIONAL ) = `true` ) ).
      RETURN.
    ENDIF.
    IF op-entity IS NOT INITIAL.
      entity = service-entities[ name = op-entity ].
      access->check( entity   = entity
                     activity = COND #( WHEN op-is_function = abap_true THEN zcl_acap_access=>activity-read
                                        ELSE zcl_acap_access=>activity-change ) ).
      DATA(event) = to_upper( op-name ).
      DATA(needed) = COND string( WHEN op-is_function = abap_true THEN zcl_acap_access=>activity-read
                                  ELSE zcl_acap_access=>activity-change ).
      " on the collection there is no row to test a condition with: only grants without where count
      access->condition( entity = entity event = event activity = needed static_only = op-collection ).
      IF on_draft = abap_true.
        " the draft of the user: handlers of <Entity>.drafts, with a row of the table entity
        draft->open( entity = entity keys = resource-keys ).
        DATA(table) = entity-source.
        entity = draft->drafts-entities[ name = entity-name && zcl_acap_draft_model=>suffix ].
        DATA(stored) = NEW zcl_acap_write( service = draft->drafts handlers = handlers request = request access = access
                                           messages = messages )->fetch( entity = entity keys = own_keys ).
        CREATE DATA row TYPE (table).
        MOVE-CORRESPONDING stored->* TO row->*.
      ELSEIF op-collection = abap_false.
        row = NEW zcl_acap_write( service = service handlers = handlers request = request access = access
                                  messages = messages )->fetch( entity = entity keys = resource-keys ).
        IF row IS NOT BOUND.
          RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No { entity-name } with this key| ).
        ENDIF.
        access->check_row( entity = entity service = service event = event activity = needed
                           where  = zcl_acap_query=>where_key( entity = entity keys = resource-keys ) ).
        IF entity-draft-root IS NOT INITIAL.
          DATA(whole) = row.
          CREATE DATA row TYPE (entity-source).
          MOVE-CORRESPONDING whole->* TO row->*.
        ENDIF.
      ENDIF.
    ENDIF.

    DATA(context) = NEW zcl_acap_context( event      = to_upper( op-name )
                                          entity     = entity
                                          request    = request
                                          data       = row
                                          messages   = messages
                                          params     = values
                                          bound_keys = own_keys
                                          service    = service ).
    DATA(called) = COND string( WHEN on_draft = abap_true THEN entity-name ELSE op-entity ).
    DATA(ran) = abap_false.
    LOOP AT handlers INTO DATA(registration) WHERE phase = zif_acap_handler=>phase-on.
      IF to_lower( registration-entity ) <> to_lower( called ) OR registration-event <> to_upper( op-name ).
        CONTINUE.
      ENDIF.
      zcl_acap_client=>touched( ).
      registration-handler->handle( context ).
      ran = abap_true.
      IF messages->has_error( ).
        RAISE EXCEPTION messages->error( ).
      ENDIF.
    ENDLOOP.
    IF ran = abap_false.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                              code    = `NOT_IMPLEMENTED`
                                              message = |{ op-name } has no handler{ COND #( WHEN on_draft = abap_true THEN | for { called }| ) }: register one with phase on and the event { to_upper( op-name ) }| ).
    ENDIF.

    IF op-returns IS INITIAL.
      result-status = 204.
      result-headers = VALUE #( ( name = `odata-version` value = version ) ).
    ELSEIF context->result_data IS BOUND OR ( op-result-structure IS NOT INITIAL AND op-returns_entity IS INITIAL ).
      result = data_reply( op = op context = context ).
    ELSEIF op-returns_entity IS NOT INITIAL.
      result = entity_reply( op = op context = context call = call ).
    ELSE.
      result = primitive_reply( op = op context = context ).
    ENDIF.
    IF messages->header_value( ) IS NOT INITIAL.
      APPEND VALUE #( name = `sap-messages` value = messages->header_value( ) ) TO result-headers.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
