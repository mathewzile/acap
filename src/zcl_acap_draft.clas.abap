"! The life of a draft: new or copied from the active entity (draftEdit), changed, and made active or discarded.
"! The rows themselves are written by ZCL_ACAP_WRITE, with the model whose entities are the draft tables
CLASS zcl_acap_draft DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! Without a change for this many days a draft is removed when its next one is made
    CONSTANTS keep_days TYPE i VALUE 30.

    "! The models of the two kinds of writes: of active entities, and of drafts (Projects.drafts)
    DATA active TYPE zif_acap_model=>ty_service READ-ONLY.
    DATA drafts TYPE zif_acap_model=>ty_service READ-ONLY.

    METHODS constructor
      IMPORTING service   TYPE zif_acap_model=>ty_service
                handlers  TYPE zif_acap_handler=>ty_registrations
                request   TYPE REF TO zif_axp_request
                access    TYPE REF TO zcl_acap_access
                messages  TYPE REF TO zcl_acap_messages
                numbers   TYPE REF TO zif_acap_numbers OPTIONAL
                max_items TYPE i DEFAULT 10000.

    "! A new draft of a root: its administrative row, which the root takes the DraftUUID from
    METHODS begin
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE REF TO data
      RAISING   zcx_axp_http_error.

    "! The link that takes the DraftUUID from the administrative row
    CLASS-METHODS admin_link
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_composition.

    "! Before a change of a draft: 404 when there is none, 403 when it is the one of another user. The user has
    "! the draft for some more time. Returns the DraftUUID
    METHODS open
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
      RETURNING VALUE(result) TYPE zacap_draft_adm-draftuuid
      RAISING   zcx_axp_http_error.

    "! 405 when the entity cannot be written this way, which holds for its drafts too
    METHODS check_allowed
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                keys   TYPE zif_acap_url=>ty_keys OPTIONAL
                event  TYPE string
      RAISING   zcx_axp_http_error.

    "! Before a write of an active entity: refused while there is a draft of it
    METHODS check_active
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                keys   TYPE zif_acap_url=>ty_keys
                delete TYPE abap_bool DEFAULT abap_false
      RAISING   zcx_axp_http_error.

    "! After a change: a value that activation would refuse stays in the draft, and becomes a message of it
    METHODS verify
      IMPORTING uuid   TYPE zacap_draft_adm-draftuuid
                entity TYPE zif_acap_model=>ty_entity
                row    TYPE REF TO data
                names  TYPE string_table
      RAISING   zcx_axp_http_error.

    "! After the rows of a draft were deleted: what is known about them goes too
    METHODS discarded
      IMPORTING uuid   TYPE zacap_draft_adm-draftuuid
                entity TYPE zif_acap_model=>ty_entity
                keys   TYPE zif_acap_url=>ty_keys
      RAISING   zcx_axp_http_error.

    "! Deletes a whole draft with one statement per table. False when a handler wants to see the rows that go, or when
    "! this is not the root: then the writer deletes them one by one
    METHODS discard
      IMPORTING uuid          TYPE zacap_draft_adm-draftuuid
                entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
                conditions    TYPE zcl_acap_condition=>ty_request
      RETURNING VALUE(result) TYPE abap_bool
      RAISING   zcx_axp_http_error.

    "! draftEdit, draftPrepare, draftActivate
    METHODS run
      IMPORTING operation     TYPE string
                entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
                preserve      TYPE abap_bool DEFAULT abap_false
                conditions    TYPE zcl_acap_condition=>ty_request OPTIONAL
      RETURNING VALUE(result) TYPE zcl_acap_write=>ty_outcome
      RAISING   zcx_axp_http_error.

    "! Takes what only the read model knows out of a body, at every level
    CLASS-METHODS strip
      IMPORTING body TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.

    "! DraftMessages of each row, as JSON
    CLASS-METHODS messages_of
      IMPORTING rows          TYPE STANDARD TABLE
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_axp_http_error.

    "! The messages of a refused activation: everything else of the request is rolled back, these are kept with the
    "! draft. Called after the ROLLBACK WORK; the caller commits when the result is true
    CLASS-METHODS store_pending
      RETURNING VALUE(result) TYPE abap_bool.
    CLASS-METHODS has_pending
      RETURNING VALUE(result) TYPE abap_bool.

  PRIVATE SECTION.
    TYPES:
      "! prefix: the path of the entity the message is about
      BEGIN OF ty_note,
        prefix  TYPE string,
        code    TYPE string,
        message TYPE string,
        target  TYPE string,
      END OF ty_note,
      ty_notes TYPE STANDARD TABLE OF ty_note WITH EMPTY KEY,
      BEGIN OF ty_place,
        name TYPE string,
        path TYPE string,
      END OF ty_place,
      ty_places TYPE HASHED TABLE OF ty_place WITH UNIQUE KEY name,
      BEGIN OF ty_pending,
        uuid TYPE zacap_draft_adm-draftuuid,
        text TYPE string,
      END OF ty_pending.
    CLASS-DATA pending TYPE ty_pending.

    DATA service TYPE zif_acap_model=>ty_service.
    DATA final TYPE zif_acap_model=>ty_service.
    DATA handlers TYPE zif_acap_handler=>ty_registrations.
    DATA request TYPE REF TO zif_axp_request.
    DATA access TYPE REF TO zcl_acap_access.
    DATA messages TYPE REF TO zcl_acap_messages.
    DATA writer TYPE REF TO zcl_acap_write.
    DATA activator TYPE REF TO zcl_acap_write.
    DATA user TYPE zacap_draft_adm-created_by.

    TYPES:
      "! A field that a request sent, by the path of its entity; name in small letters
      BEGIN OF ty_sent,
        prefix TYPE string,
        name   TYPE string,
      END OF ty_sent,
      ty_sents TYPE STANDARD TABLE OF ty_sent WITH EMPTY KEY.
    "! Whether an entity of the tree with this root has an @assert
    METHODS has_asserts
      IMPORTING root          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    "! The messages of @assert for the whole draft, since a change of a child can make its parent wrong. A message is new
    "! only when the request sent a field that the check looks at, or the check looks at other entities
    METHODS judge
      IMPORTING uuid  TYPE zacap_draft_adm-draftuuid
                root  TYPE string
                sent  TYPE ty_sents OPTIONAL
      CHANGING  notes TYPE ty_notes
      RAISING   zcx_axp_http_error.

    METHODS edit
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
                preserve      TYPE abap_bool
                conditions    TYPE zcl_acap_condition=>ty_request
      RETURNING VALUE(result) TYPE zcl_acap_write=>ty_outcome
      RAISING   zcx_axp_http_error.
    METHODS activate
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
                conditions    TYPE zcl_acap_condition=>ty_request
      RETURNING VALUE(result) TYPE zcl_acap_write=>ty_outcome
      RAISING   zcx_axp_http_error.
    "! The draft as the body of the write that makes it active: only what differs from the active entity.
    "! notes: what is wrong with it. places: where each changed entity is in the tree. changed: there is something to
    "! write. above: the path of the entity it is composed into, or of the root itself, which has no composition
    METHODS gather
      IMPORTING uuid          TYPE zacap_draft_adm-draftuuid
                entity        TYPE string
                row           TYPE REF TO data
                old           TYPE REF TO data
                above         TYPE string
                part          TYPE zif_acap_model=>ty_composition OPTIONAL
      EXPORTING changed       TYPE abap_bool
      CHANGING  notes         TYPE ty_notes
                places        TYPE ty_places
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS path_below
      IMPORTING above         TYPE string
                part          TYPE zif_acap_model=>ty_composition
                entity        TYPE string
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE string.
    TYPES:
      ty_refs TYPE STANDARD TABLE OF REF TO data WITH EMPTY KEY,
      "! The children of one parent: name is the kind of row and the entity, link the values of the link fields
      BEGIN OF ty_group,
        name TYPE string,
        link TYPE string,
        rows TYPE ty_refs,
      END OF ty_group,
      BEGIN OF ty_loaded,
        name TYPE string,
        rows TYPE REF TO data,
      END OF ty_loaded,
      "! number: the key that takes the place of the temporary one
      BEGIN OF ty_number,
        temporary TYPE string,
        entity    TYPE string,
        depth     TYPE i,
        number    TYPE string,
      END OF ty_number.
    DATA groups TYPE HASHED TABLE OF ty_group WITH UNIQUE KEY name link.
    DATA loaded TYPE HASHED TABLE OF ty_loaded WITH UNIQUE KEY name.
    "! what waits for a number, and then the numbers
    DATA waiting TYPE HASHED TABLE OF ty_number WITH UNIQUE KEY temporary.
    DATA numbered TYPE HASHED TABLE OF ty_number WITH UNIQUE KEY temporary.
    "! The children of a row, which is one of the draft or an active one. All rows of an entity are read at once
    METHODS children_of
      IMPORTING uuid          TYPE zacap_draft_adm-draftuuid
                entity        TYPE string
                composition   TYPE zif_acap_model=>ty_composition
                row           TYPE REF TO data
                is_draft      TYPE abap_bool
      RETURNING VALUE(result) TYPE ty_refs.
    "! The values of some fields as one text, to find rows by
    CLASS-METHODS text_of
      IMPORTING names         TYPE string_table
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE string.
    "! Draws the numbers for everything new that waits for one
    METHODS draw_numbers
      RAISING zcx_axp_http_error.
    "! The row with the numbers in place of the temporary keys, wherever they are
    METHODS with_numbers
      IMPORTING row           TYPE REF TO data
      RETURNING VALUE(result) TYPE REF TO data.
    "! Copies active rows and everything below them into the draft tables, inside the database: one statement for each
    "! table. where: the root; the rows of the others are those below what was copied before
    METHODS copy
      IMPORTING entity      TYPE string
                uuid        TYPE zacap_draft_adm-draftuuid
                where       TYPE string OPTIONAL
                parent      TYPE string OPTIONAL
                composition TYPE zif_acap_model=>ty_composition OPTIONAL
      RAISING   zcx_axp_http_error.
    "! What is wrong with one value; empty when it is fine
    CLASS-METHODS problem_of
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                field         TYPE zif_acap_model=>ty_field
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE string.
    "! Projects(projectId='1',IsActiveEntity=false)/Tasks(...)
    METHODS path_of
      IMPORTING entity        TYPE string
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE string.
    METHODS key_of
      IMPORTING entity        TYPE string
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE string.
    "! All rows of a draft, whatever the entity
    METHODS remove
      IMPORTING root TYPE string
                uuid TYPE zacap_draft_adm-draftuuid.
    METHODS remove_old
      IMPORTING entity TYPE zif_acap_model=>ty_entity.
    METHODS new_admin
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE zacap_draft_adm
      RAISING   zcx_axp_http_error.
    "! Still kept for its user
    CLASS-METHODS in_process
      IMPORTING admin         TYPE zacap_draft_adm
      RETURNING VALUE(result) TYPE abap_bool.
    CLASS-METHODS exists_error
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    CLASS-METHODS locked_error
      IMPORTING user          TYPE clike
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    METHODS fire
      IMPORTING phase         TYPE string
                event         TYPE string
                entity        TYPE zif_acap_model=>ty_entity
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE abap_bool
      RAISING   zcx_axp_http_error.
    CLASS-METHODS js
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS to_text
      IMPORTING notes         TYPE ty_notes
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS to_notes
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE ty_notes
      RAISING   zcx_axp_http_error.
    "! notes as the error of the action: targets start at its binding parameter
    CLASS-METHODS as_error
      IMPORTING notes         TYPE ty_notes
                root          TYPE string
                status        TYPE i DEFAULT 400
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_draft IMPLEMENTATION.

  METHOD constructor.
    me->service = service.
    me->handlers = handlers.
    me->request = request.
    me->access = access.
    me->messages = messages.
    active = zcl_acap_draft_model=>active( service ).
    drafts = zcl_acap_draft_model=>drafts( service ).
    final = zcl_acap_draft_model=>activation( service ).
    writer = NEW zcl_acap_write( service = drafts handlers = handlers request = request access = access
                                 messages = messages numbers = numbers max_items = max_items ).
    activator = NEW zcl_acap_write( service = final handlers = handlers request = request access = access
                                    messages = messages numbers = numbers max_items = max_items ).
    user = cl_abap_context_info=>get_user_technical_name( ).
  ENDMETHOD.


  METHOD js.
    result = |"{ escape( val = value format = cl_abap_format=>e_json_string ) }"|.
  ENDMETHOD.


  METHOD exists_error.
    result = NEW #( status = 409 code = `DRAFT_ALREADY_EXISTS` message = `A draft for this entity already exists` ).
  ENDMETHOD.


  METHOD locked_error.
    result = NEW #( status = 403 code = `DRAFT_LOCKED_BY_ANOTHER_USER` message = |The entity is locked by user "{ user }"| ).
  ENDMETHOD.


  METHOD in_process.
    result = xsdbool( admin-in_process_by IS NOT INITIAL
                      AND utclong_diff( high = utclong_current( ) low = admin-changed_at ) < zcl_acap_draft_model=>lock_seconds ).
  ENDMETHOD.


  METHOD admin_link.
    result = VALUE #( links = VALUE #( ( parent_field = zcl_acap_draft_model=>uuid child_field = zcl_acap_draft_model=>uuid ) ) ).
  ENDMETHOD.


  METHOD strip.
    CASE body->get_kind( ).
      WHEN zif_axp_json_node=>kind-object.
        LOOP AT VALUE string_table( ( `IsActiveEntity` ) ( `HasActiveEntity` ) ( `HasDraftEntity` ) ( `DraftMessages` )
                                    ( `SiblingEntity` ) ( zcl_acap_draft_model=>admin ) ) INTO DATA(name).
          IF body->has( name ).
            body->remove( name ).
          ENDIF.
        ENDLOOP.
        LOOP AT body->names( ) INTO name.
          strip( body->get( name ) ).
        ENDLOOP.
      WHEN zif_axp_json_node=>kind-array.
        DO body->size( ) TIMES.
          strip( body->at( sy-index ) ).
        ENDDO.
    ENDCASE.
  ENDMETHOD.


  METHOD new_admin.
    TRY.
        result = VALUE #( draftuuid     = cl_system_uuid=>create_uuid_x16_static( )
                          root_table    = to_upper( entity-draft-table )
                          created_at    = utclong_current( )
                          created_by    = user
                          changed_at    = utclong_current( )
                          changed_by    = user
                          in_process_by = user ).
      CATCH cx_uuid_error INTO DATA(error).
        RAISE EXCEPTION zcx_axp_http_error=>internal( message = error->get_text( ) ).
    ENDTRY.
    INSERT zacap_draft_adm FROM @result.
    zcl_acap_source=>forget_drafts( ).
    zcl_acap_client=>touched( ).
  ENDMETHOD.


  METHOD remove.
    LOOP AT service-entities INTO DATA(entity) WHERE draft-root = root.
      DATA(table) = to_upper( entity-draft-table ).
      DELETE FROM (table) WHERE draftuuid = @uuid.
    ENDLOOP.
    DELETE FROM zacap_draft_adm WHERE draftuuid = @uuid.
    zcl_acap_source=>forget_drafts( ).
    zcl_acap_client=>touched( ).
  ENDMETHOD.


  METHOD remove_old.
    DATA(limit) = utclong_add( val = utclong_current( ) days = - keep_days ).
    DATA(table) = CONV zacap_draft_adm-root_table( to_upper( entity-draft-table ) ).
    SELECT draftuuid FROM zacap_draft_adm WHERE root_table = @table AND changed_at < @limit INTO TABLE @DATA(old).
    LOOP AT old INTO DATA(draft).
      remove( root = entity-name uuid = draft-draftuuid ).
    ENDLOOP.
  ENDMETHOD.


  METHOD begin.
    check_allowed( entity = entity event = zif_acap_handler=>event-create ).
    remove_old( entity ).
    DATA(admin) = new_admin( entity ).
    result = NEW zacap_draft_adm( admin ).
  ENDMETHOD.


  METHOD check_allowed.
    DATA(own) = active-entities[ name = entity-name ].
    CASE event.
      WHEN zif_acap_handler=>event-create.
        IF own-insertable = abap_false.
          RAISE EXCEPTION zcx_axp_http_error=>method_not_allowed( message = |{ entity-name } cannot be created| ).
        ENDIF.
        access->check( entity = own activity = zcl_acap_access=>activity-create ).
        access->condition( entity = own event = `CREATE` activity = zcl_acap_access=>activity-create ).
      WHEN OTHERS.
        " what is new in the draft can be changed and removed there, whatever holds for active entities
        DATA(is_update) = xsdbool( event = zif_acap_handler=>event-update ).
        IF ( is_update = abap_true AND own-updatable = abap_true ) OR ( is_update = abap_false AND own-deletable = abap_true )
            OR ( is_update = abap_false AND entity-name = entity-draft-root ).
          RETURN.
        ENDIF.
        DATA(row) = writer->fetch( entity = drafts-entities[ name = entity-name && zcl_acap_draft_model=>suffix ]
                                   keys   = zcl_acap_draft_model=>own_keys( keys )
                                   streams = abap_false ).
        IF row IS BOUND.
          ASSIGN COMPONENT zcl_acap_draft_model=>has_active OF STRUCTURE row->* TO FIELD-SYMBOL(<has_active>).
          IF <has_active> = abap_true.
            RAISE EXCEPTION zcx_axp_http_error=>method_not_allowed(
              message = |{ entity-name } cannot be { COND string( WHEN is_update = abap_true THEN `changed` ELSE `deleted` ) }| ).
          ENDIF.
        ENDIF.
    ENDCASE.
  ENDMETHOD.


  METHOD open.
    DATA(row) = writer->fetch( entity = drafts-entities[ name = entity-name && zcl_acap_draft_model=>suffix ]
                               keys   = zcl_acap_draft_model=>own_keys( keys )
                               streams = abap_false ).
    IF row IS NOT BOUND.
      RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No draft of { entity-name } with this key| ).
    ENDIF.
    ASSIGN COMPONENT zcl_acap_draft_model=>uuid OF STRUCTURE row->* TO FIELD-SYMBOL(<uuid>).
    result = <uuid>.
    SELECT SINGLE * FROM zacap_draft_adm WHERE draftuuid = @result INTO @DATA(admin).
    IF admin-created_by <> user.
      RAISE EXCEPTION locked_error( admin-created_by ).
    ENDIF.
    " also makes a second request for the same draft wait
    DATA(now) = utclong_current( ).
    UPDATE zacap_draft_adm SET changed_at = @now, changed_by = @user, in_process_by = @user WHERE draftuuid = @result.
    zcl_acap_client=>touched( ).
  ENDMETHOD.


  METHOD check_active.
    DATA(table) = to_upper( entity-draft-table ).
    DATA(where) = zcl_acap_query=>where_key( entity = active-entities[ name = entity-name ]
                                             keys   = zcl_acap_draft_model=>own_keys( keys ) ).
    DATA uuid TYPE zacap_draft_adm-draftuuid.
    SELECT SINGLE draftuuid FROM (table) WHERE (where) INTO @uuid.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    IF delete = abap_false.
      RAISE EXCEPTION exists_error( ).
    ENDIF.
    SELECT SINGLE * FROM zacap_draft_adm WHERE draftuuid = @uuid INTO @DATA(admin).
    IF admin-in_process_by <> user AND in_process( admin ) = abap_true.
      RAISE EXCEPTION locked_error( admin-in_process_by ).
    ENDIF.
    RAISE EXCEPTION NEW zcx_axp_http_error( status  = 403
                                           code    = `DRAFT_ACTIVE_DELETE_FORBIDDEN_DRAFT_EXISTS`
                                           message = `Entity cannot be deleted because a draft exists` ).
  ENDMETHOD.


  METHOD key_of.
    DATA(own) = active-entities[ name = entity ].
    DATA(target) = service-entities[ name = entity ].
    result = zcl_acap_query=>key_text( entity = target
                                       keys   = zcl_acap_draft_model=>flagged( entity = target
                                                                               keys   = writer->keys_of( entity = own row = row )
                                                                               active = abap_false ) ).
  ENDMETHOD.


  METHOD path_of.
    IF service-entities[ name = entity ]-draft-root = entity.
      result = entity && key_of( entity = entity row = row ).
      RETURN.
    ENDIF.
    LOOP AT active-entities INTO DATA(parent).
      READ TABLE parent-compositions INTO DATA(composition) WITH KEY target = entity.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      DATA above TYPE REF TO data.
      CREATE DATA above TYPE (parent-source).
      LOOP AT composition-links INTO DATA(link).
        ASSIGN COMPONENT link-parent_field OF STRUCTURE above->* TO FIELD-SYMBOL(<parent>).
        ASSIGN COMPONENT link-child_field OF STRUCTURE row->* TO FIELD-SYMBOL(<child>).
        <parent> = <child>.
      ENDLOOP.
      result = path_of( entity = parent-name row = above ) && `/` && composition-name
            && COND string( WHEN composition-many = abap_true THEN key_of( entity = entity row = row ) ).
      RETURN.
    ENDLOOP.
  ENDMETHOD.


  METHOD problem_of.
    ASSIGN COMPONENT field-name OF STRUCTURE row->* TO FIELD-SYMBOL(<value>).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    IF <value> IS INITIAL.
      IF line_exists( entity-required[ table_line = field-name ] ).
        result = COND #( WHEN field-required_text IS NOT INITIAL THEN field-required_text ELSE |{ field-prop } is required| ).
      ENDIF.
      RETURN.
    ENDIF.
    TRY.
        zcl_acap_body=>verify( field = field value = <value> ).
      CATCH zcx_axp_http_error INTO DATA(error).
        result = error->message.
    ENDTRY.
  ENDMETHOD.


  METHOD to_text.
    DATA items TYPE string_table.
    LOOP AT notes INTO DATA(note).
      APPEND |\{"prefix":{ js( note-prefix ) },"code":{ js( note-code ) },"message":{ js( note-message ) },"target":{ js( note-target ) }\}| TO items.
    ENDLOOP.
    IF items IS NOT INITIAL.
      result = |[{ concat_lines_of( table = items sep = `,` ) }]|.
    ENDIF.
  ENDMETHOD.


  METHOD to_notes.
    IF text IS INITIAL.
      RETURN.
    ENDIF.
    DATA(list) = zcl_axp_json_tree=>parse( text ).
    DO list->size( ) TIMES.
      DATA(item) = list->at( sy-index ).
      APPEND VALUE #( prefix  = item->get( `prefix` )->as_string( )
                      code    = item->get( `code` )->as_string( )
                      message = item->get( `message` )->as_string( )
                      target  = item->get( `target` )->as_string( ) ) TO result.
    ENDDO.
  ENDMETHOD.


  METHOD has_asserts.
    LOOP AT active-entities INTO DATA(entity) WHERE asserts IS NOT INITIAL.
      IF service-entities[ name = entity-name ]-draft-root = root.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD judge.
    DATA(before) = notes.
    DELETE notes WHERE code = zcl_acap_assert=>code.
    " an association that leads back to the parent of a composition leads to its draft here
    DATA(tree) = drafts.
    LOOP AT tree-entities ASSIGNING FIELD-SYMBOL(<child>).
      LOOP AT <child>-associations ASSIGNING FIELD-SYMBOL(<up>) WHERE owned = abap_false.
        READ TABLE drafts-entities INTO DATA(parent) WITH KEY name = <up>-target && zcl_acap_draft_model=>suffix.
        IF sy-subrc <> 0.
          CONTINUE.
        ENDIF.
        LOOP AT parent-compositions INTO DATA(down) WHERE target = <child>-name.
          DATA(same) = xsdbool( lines( down-links ) = lines( <up>-links ) + 1 ).
          LOOP AT <up>-links INTO DATA(link).
            IF NOT line_exists( down-links[ parent_field = link-child_field child_field = link-parent_field ] ).
              same = abap_false.
            ENDIF.
          ENDLOOP.
          IF same = abap_true.
            <up>-target = parent-name.
            APPEND VALUE #( parent_field = zcl_acap_draft_model=>uuid child_field = zcl_acap_draft_model=>uuid ) TO <up>-links.
            EXIT.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
    ENDLOOP.

    LOOP AT active-entities INTO DATA(own) WHERE asserts IS NOT INITIAL.
      IF service-entities[ name = own-name ]-draft-root <> root.
        CONTINUE.
      ENDIF.
      DATA(draft) = tree-entities[ name = own-name && zcl_acap_draft_model=>suffix ].
      draft-asserts = own-asserts.
      LOOP AT zcl_acap_assert=>failures( service = tree entity = draft
                                     where   = |{ zcl_acap_draft_model=>uuid } = '{ uuid }'| ) INTO DATA(finding).
        DATA(prefix) = path_of( entity = own-name row = finding-row ).
        DATA(shown) = xsdbool( finding-reaches = abap_true
                               OR line_exists( before[ prefix = prefix code = zcl_acap_assert=>code target = finding-target ] ) ).
        LOOP AT sent INTO DATA(one) WHERE prefix = prefix.
          IF line_exists( finding-fields[ table_line = one-name ] ).
            shown = abap_true.
          ENDIF.
        ENDLOOP.
        IF shown = abap_true.
          APPEND VALUE #( prefix = prefix code = zcl_acap_assert=>code message = finding-message target = finding-target ) TO notes.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD verify.
    SELECT SINGLE messages FROM zacap_draft_adm WHERE draftuuid = @uuid INTO @DATA(text).
    DATA(notes) = to_notes( text ).
    DATA(before) = notes.
    DATA(own) = active-entities[ name = entity-name ].
    DATA(path) = path_of( entity = entity-name row = row ).
    DATA sent TYPE ty_sents.
    LOOP AT names INTO DATA(name).
      READ TABLE own-fields INTO DATA(field) WITH KEY prop = name.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      " an expression may name a field by its column or by its property
      sent = VALUE #( BASE sent
                      ( prefix = path name = field-name )
                      ( prefix = path name = to_lower( field-prop ) )
                      ( prefix = |{ path }/{ field-via }| name = to_lower( field-via_prop ) ) ).
      DELETE notes WHERE prefix = path AND target = name AND code <> zcl_acap_assert=>code.
      DATA(problem) = ``.
      IF field-via IS INITIAL.
        problem = problem_of( entity = own field = field row = row ).
      ELSE.
        " a field of the one child
        DATA(draft) = drafts-entities[ name = entity-name && zcl_acap_draft_model=>suffix ].
        DATA(composition) = draft-compositions[ name = field-via ].
        DATA(child_row) = writer->fetch( entity = drafts-entities[ name = composition-target ]
                                         keys   = writer->one_keys( parent = draft composition = composition parent_row = row ) ).
        IF child_row IS BOUND.
          DATA(child) = active-entities[ name = own-compositions[ name = field-via ]-target ].
          problem = problem_of( entity = child field = child-fields[ prop = field-via_prop ] row = child_row ).
        ENDIF.
      ENDIF.
      IF problem IS NOT INITIAL.
        APPEND VALUE #( prefix = path code = `BAD_REQUEST` message = problem target = name ) TO notes.
      ENDIF.
    ENDLOOP.
    IF has_asserts( entity-draft-root ) = abap_true.
      judge( EXPORTING uuid = uuid root = entity-draft-root sent = sent CHANGING notes = notes ).
    ENDIF.
    IF notes <> before.
      text = to_text( notes ).
      UPDATE zacap_draft_adm SET messages = @text WHERE draftuuid = @uuid.
    ENDIF.
  ENDMETHOD.


  METHOD discarded.
    IF entity-name = entity-draft-root.
      remove( root = entity-name uuid = uuid ).
      RETURN.
    ENDIF.
    SELECT SINGLE messages FROM zacap_draft_adm WHERE draftuuid = @uuid INTO @DATA(text).
    DATA(notes) = to_notes( text ).
    DATA(judged) = has_asserts( entity-draft-root ).
    IF notes IS INITIAL AND judged = abap_false.
      RETURN.
    ENDIF.
    " the step of the path that names the entity, and everything below it
    DATA(step) = zcl_acap_query=>key_text( entity = entity
                                           keys   = zcl_acap_draft_model=>flagged( entity = entity keys = keys active = abap_false ) ).
    DATA(kept) = VALUE ty_notes( ).
    LOOP AT notes INTO DATA(note).
      IF find( val = note-prefix sub = step ) < 0 OR find( val = note-prefix sub = `/` ) < 0.
        APPEND note TO kept.
      ENDIF.
    ENDLOOP.
    IF judged = abap_true.
      judge( EXPORTING uuid = uuid root = entity-draft-root CHANGING notes = kept ).
    ENDIF.
    text = to_text( kept ).
    UPDATE zacap_draft_adm SET messages = @text WHERE draftuuid = @uuid.
  ENDMETHOD.


  METHOD messages_of.
    TYPES: BEGIN OF ty_of_draft,
             draftuuid TYPE zacap_draft_adm-draftuuid,
             messages  TYPE string,
           END OF ty_of_draft.
    DATA known TYPE HASHED TABLE OF ty_of_draft WITH UNIQUE KEY draftuuid.
    LOOP AT rows ASSIGNING FIELD-SYMBOL(<row>).
      DATA(list) = `[]`.
      ASSIGN COMPONENT zcl_acap_draft_model=>flag OF STRUCTURE <row> TO FIELD-SYMBOL(<active>).
      ASSIGN COMPONENT zcl_acap_draft_model=>uuid OF STRUCTURE <row> TO FIELD-SYMBOL(<uuid>).
      IF <active> = abap_false.
        " the rows of one draft share it: a page seldom has more than a few
        READ TABLE known INTO DATA(draft) WITH TABLE KEY draftuuid = <uuid>.
        IF sy-subrc <> 0.
          draft = VALUE #( draftuuid = <uuid> ).
          SELECT SINGLE messages FROM zacap_draft_adm WHERE draftuuid = @draft-draftuuid INTO @DATA(text).
          IF sy-subrc = 0.
            DATA(items) = VALUE string_table( ).
            LOOP AT to_notes( text ) INTO DATA(note).
              APPEND |\{"code":{ js( note-code ) },"message":{ js( note-message ) },|
                  && |"target":{ js( |/{ note-prefix }{ COND string( WHEN note-target IS NOT INITIAL THEN `/` && note-target ) }| ) },|
                  && |"additionalTargets":[],"transition":false,"numericSeverity":4,"longtextUrl":null\}| TO items.
            ENDLOOP.
            draft-messages = concat_lines_of( table = items sep = `,` ).
          ENDIF.
          INSERT draft INTO TABLE known.
        ENDIF.
        list = |[{ draft-messages }]|.
      ENDIF.
      APPEND list TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD has_pending.
    result = xsdbool( pending IS NOT INITIAL ).
  ENDMETHOD.


  METHOD store_pending.
    IF pending IS INITIAL.
      RETURN.
    ENDIF.
    UPDATE zacap_draft_adm SET messages = @pending-text WHERE draftuuid = @pending-uuid.
    result = xsdbool( sy-dbcnt > 0 ).
    CLEAR pending.
  ENDMETHOD.


  METHOD fire.
    DATA(context) = NEW zcl_acap_context( event = event entity = entity request = request data = row messages = messages ).
    LOOP AT handlers INTO DATA(registration) WHERE phase = phase AND event = event.
      IF to_lower( registration-entity ) <> to_lower( entity-name ).
        CONTINUE.
      ENDIF.
      zcl_acap_client=>touched( ).
      registration-handler->handle( context ).
      IF messages->has_error( ).
        RAISE EXCEPTION messages->error( ).
      ENDIF.
    ENDLOOP.
    result = context->handled.
  ENDMETHOD.


  METHOD run.
    DATA(is_draft) = zcl_acap_draft_model=>is_draft( keys ).
    IF operation = `draftEdit`.
      IF is_draft = abap_true.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `draftEdit is called on an active entity` ).
      ENDIF.
      result = edit( entity = entity keys = keys preserve = preserve conditions = conditions ).
      RETURN.
    ENDIF.
    IF is_draft = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ operation } is called on a draft| ).
    ENDIF.
    IF operation = `draftActivate`.
      result = activate( entity = entity keys = keys conditions = conditions ).
      RETURN.
    ENDIF.
    open( entity = entity keys = keys ).
    result-status = 200.
    result-keys = keys.
  ENDMETHOD.


  METHOD copy.
    DATA(own) = active-entities[ name = entity ].
    DATA(table) = to_upper( service-entities[ name = entity ]-draft-table ).
    DATA(columns) = VALUE string_table( ).
    DATA(known) = VALUE string_table( ).
    LOOP AT CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_name( to_upper( own-source ) ) )->get_included_view( ) INTO DATA(column).
      APPEND to_upper( column-name ) TO known.
    ENDLOOP.
    " what is not copied: the content of a stream, which is read from the active entity until there is another one
    DATA blank TYPE REF TO data.
    CREATE DATA blank TYPE (table).
    ASSIGN blank->* TO FIELD-SYMBOL(<blank>).
    " the columns of the result go into those of the table by their position
    LOOP AT CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_name( table ) )->get_included_view( ) INTO column.
      DATA(name) = to_upper( column-name ).
      DATA(is_stream) = abap_false.
      LOOP AT own-streams INTO DATA(stream).
        is_stream = xsdbool( is_stream = abap_true OR to_upper( stream-name ) = name ).
      ENDLOOP.
      IF name = to_upper( zcl_acap_draft_model=>uuid ).
        APPEND |@uuid AS { name }| TO columns.
      ELSEIF name = to_upper( zcl_acap_draft_model=>has_active ).
        APPEND |'X' AS { name }| TO columns.
      ELSEIF line_exists( known[ table_line = name ] ) AND is_stream = abap_false.
        APPEND |s~{ name } AS { name }| TO columns.
      ELSEIF columns IS NOT INITIAL OR is_stream = abap_true.
        APPEND |@<blank>-{ name } AS { name }| TO columns.
      ENDIF.
    ENDLOOP.
    DATA(what) = concat_lines_of( table = columns sep = `, ` ).
    DATA(from) = |{ to_upper( own-source ) } AS s|.
    DATA(condition) = where.
    IF parent IS NOT INITIAL.
      DATA(links) = VALUE string_table( FOR link IN composition-links ( |s~{ link-child_field } = d~{ link-parent_field }| ) ).
      from = |{ from } INNER JOIN { to_upper( service-entities[ name = parent ]-draft-table ) } AS d ON { concat_lines_of( table = links sep = ` AND ` ) }|.
      condition = |d~{ zcl_acap_draft_model=>uuid } = @uuid|.
    ENDIF.
    TRY.
        INSERT (table) FROM ( SELECT (what) FROM (from) WHERE (condition) ).
        " no rows: nothing below here either
        IF sy-dbcnt = 0.
          RETURN.
        ENDIF.
      CATCH cx_sy_open_sql_db.
        RAISE EXCEPTION exists_error( ).
    ENDTRY.
    LOOP AT own-compositions INTO DATA(below).
      copy( entity = below-target uuid = uuid parent = entity composition = below ).
    ENDLOOP.
  ENDMETHOD.


  METHOD path_below.
    result = COND #( WHEN part IS INITIAL THEN above
                     ELSE above && `/` && part-name && COND string( WHEN part-many = abap_true THEN key_of( entity = entity row = row ) ) ).
  ENDMETHOD.


  METHOD text_of.
    LOOP AT names INTO DATA(name).
      ASSIGN COMPONENT name OF STRUCTURE row->* TO FIELD-SYMBOL(<value>).
      result = |{ result }{ <value> }\n|.
    ENDLOOP.
  ENDMETHOD.


  METHOD children_of.
    DATA(child) = active-entities[ name = composition-target ].
    DATA(name) = |{ COND string( WHEN is_draft = abap_true THEN `draft` ELSE `active` ) } { child-name }|.
    DATA(names) = VALUE string_table( FOR link IN composition-links ( link-child_field ) ).
    IF NOT line_exists( loaded[ name = name ] ).
      DATA rows TYPE REF TO data.
      FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
      IF is_draft = abap_true.
        DATA(table) = to_upper( service-entities[ name = child-name ]-draft-table ).
        CREATE DATA rows TYPE STANDARD TABLE OF (table).
        ASSIGN rows->* TO <rows>.
        SELECT * FROM (table) WHERE draftuuid = @uuid INTO CORRESPONDING FIELDS OF TABLE @<rows>.
      ELSE.
        DATA(parent) = active-entities[ name = entity ].
        DATA(links) = VALUE string_table( FOR link IN composition-links ( |s~{ link-child_field } = p~{ link-parent_field }| ) ).
        DATA(same) = VALUE string_table( FOR key IN parent-keys ( |d~{ key } = p~{ key }| ) ).
        DATA(from) = |{ to_upper( child-source ) } AS s INNER JOIN { to_upper( parent-source ) } AS p ON { concat_lines_of( table = links sep = ` AND ` ) } |
                  && |INNER JOIN { to_upper( service-entities[ name = entity ]-draft-table ) } AS d ON { concat_lines_of( table = same sep = ` AND ` ) }|.
        DATA(what) = `s~` && replace( val = activator->columns( entity = child streams = abap_false ) sub = `, ` with = `, s~` occ = 0 ).
        CREATE DATA rows TYPE STANDARD TABLE OF (child-source).
        ASSIGN rows->* TO <rows>.
        SELECT (what) FROM (from) WHERE d~draftuuid = @uuid INTO CORRESPONDING FIELDS OF TABLE @<rows>.
      ENDIF.
      INSERT VALUE #( name = name rows = rows ) INTO TABLE loaded.
      LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<row>).
        DATA(one) = REF data( <row> ).
        DATA(values) = text_of( names = names row = one ).
        ASSIGN groups[ name = name link = values ] TO FIELD-SYMBOL(<group>).
        IF sy-subrc <> 0.
          INSERT VALUE #( name = name link = values ) INTO TABLE groups ASSIGNING <group>.
        ENDIF.
        APPEND one TO <group>-rows.
      ENDLOOP.
    ENDIF.
    " the values as the child has them: the fields of a link may have different types
    DATA wanted TYPE REF TO data.
    CREATE DATA wanted TYPE (child-source).
    LOOP AT composition-links INTO DATA(field).
      ASSIGN COMPONENT field-child_field OF STRUCTURE wanted->* TO FIELD-SYMBOL(<to>).
      ASSIGN COMPONENT field-parent_field OF STRUCTURE row->* TO FIELD-SYMBOL(<from>).
      <to> = <from>.
    ENDLOOP.
    result = VALUE #( groups[ name = name link = text_of( names = names row = wanted ) ]-rows OPTIONAL ).
  ENDMETHOD.


  METHOD draw_numbers.
    DATA ordered TYPE STANDARD TABLE OF ty_number WITH EMPTY KEY.
    ordered = waiting.
    SORT ordered BY depth temporary.
    LOOP AT ordered INTO DATA(next).
      DATA(own) = active-entities[ name = next-entity ].
      DATA row TYPE REF TO data.
      CREATE DATA row TYPE (own-source).
      activator->number_key( entity = own row = row ).
      ASSIGN COMPONENT own-number_field OF STRUCTURE row->* TO FIELD-SYMBOL(<number>).
      next-number = <number>.
      INSERT next INTO TABLE numbered.
    ENDLOOP.
    CLEAR waiting.
  ENDMETHOD.


  METHOD with_numbers.
    result = row.
    IF numbered IS INITIAL.
      RETURN.
    ENDIF.
    CREATE DATA result LIKE row->*.
    result->* = row->*.
    DO.
      ASSIGN COMPONENT sy-index OF STRUCTURE result->* TO FIELD-SYMBOL(<value>).
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      DATA(kind) = cl_abap_typedescr=>describe_by_data( <value> )->type_kind.
      IF kind <> cl_abap_typedescr=>typekind_char AND kind <> cl_abap_typedescr=>typekind_string.
        CONTINUE.
      ENDIF.
      READ TABLE numbered INTO DATA(number) WITH TABLE KEY temporary = CONV string( <value> ).
      IF sy-subrc = 0.
        <value> = number-number.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD discard.
    IF entity-name <> entity-draft-root.
      RETURN.
    ENDIF.
    LOOP AT service-entities INTO DATA(member) WHERE draft-root = entity-name.
      IF writer->has_handlers( entity = drafts-entities[ name = member-name && zcl_acap_draft_model=>suffix ]
                               event  = zif_acap_handler=>event-delete ) = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
    DATA(own) = drafts-entities[ name = entity-name && zcl_acap_draft_model=>suffix ].
    writer->check_match( entity     = own
                         row        = writer->fetch( entity = own keys = zcl_acap_draft_model=>own_keys( keys ) streams = abap_false )
                         conditions = conditions ).
    remove( root = entity-name uuid = uuid ).
    result = abap_true.
  ENDMETHOD.


  METHOD edit.
    DATA(own) = active-entities[ name = entity-name ].
    DATA(own_keys) = zcl_acap_draft_model=>own_keys( keys ).
    IF own-updatable = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>method_not_allowed( message = |{ entity-name } cannot be changed| ).
    ENDIF.
    access->check( entity = own activity = zcl_acap_access=>activity-change ).
    " a write of the active entity that is under way is waited for: the draft starts from what it stored
    DATA(where) = zcl_acap_query=>where_key( entity = own keys = own_keys ).
    DATA row TYPE REF TO data.
    IF activator->hold( entity = own keys = own_keys ) = abap_true.
      row = activator->fetch( entity = own keys = own_keys streams = abap_false ).
    ENDIF.
    IF row IS NOT BOUND.
      RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No { entity-name } with this key| ).
    ENDIF.
    access->check_row( entity = own service = active where = where event = `UPDATE` activity = zcl_acap_access=>activity-change ).
    IF conditions-if_match IS NOT INITIAL.
      zcl_acap_condition=>check( conditions = VALUE #( if_match = conditions-if_match )
                                 exists     = abap_true
                                 tag        = COND #( WHEN own-etag IS NOT INITIAL
                                                      THEN zcl_acap_json=>etag( fields = own-fields etag_field = own-etag data = row->* ) ) ).
    ENDIF.

    DATA(table) = to_upper( entity-draft-table ).
    DATA uuid TYPE zacap_draft_adm-draftuuid.
    SELECT SINGLE draftuuid FROM (table) WHERE (where) INTO @uuid.
    IF sy-subrc = 0.
      SELECT SINGLE * FROM zacap_draft_adm WHERE draftuuid = @uuid INTO @DATA(existing).
      IF preserve = abap_true OR in_process( existing ) = abap_true.
        RAISE EXCEPTION exists_error( ).
      ENDIF.
      remove( root = entity-name uuid = uuid ).
    ENDIF.
    remove_old( entity ).

    fire( phase = zif_acap_handler=>phase-before event = zif_acap_handler=>event-edit entity = own row = row ).
    IF fire( phase = zif_acap_handler=>phase-on event = zif_acap_handler=>event-edit entity = own row = row ) = abap_false.
      DATA(admin) = new_admin( entity ).
      copy( entity = entity-name uuid = admin-draftuuid where = where ).
    ENDIF.
    fire( phase = zif_acap_handler=>phase-after event = zif_acap_handler=>event-edit entity = own row = row ).
    result-status = 201.
    result-keys = zcl_acap_draft_model=>flagged( entity = entity keys = own_keys active = abap_false ).
  ENDMETHOD.


  METHOD gather.
    changed = abap_false.
    DATA(own) = final-entities[ name = entity ].
    DATA(given) = with_numbers( row ).
    DATA(late_field) = COND string( WHEN own-number_late = abap_true AND old IS NOT BOUND
                                    THEN active-entities[ name = entity ]-number_field ).
    DATA members TYPE string_table.
    DATA child_changed TYPE abap_bool.
    LOOP AT own-fields INTO DATA(field) WHERE virtual = abap_false AND path IS INITIAL.
      IF field-read_only = abap_true.
        CONTINUE.
      ENDIF.
      ASSIGN COMPONENT field-name OF STRUCTURE given->* TO FIELD-SYMBOL(<value>).
      " waits for its number, which is drawn when nothing else is wrong
      IF field-name = late_field AND numbered IS INITIAL.
        DATA(temporary) = CONV string( <value> ).
        IF find( val = temporary sub = zcl_acap_write=>temporary_prefix ) = 0.
          INSERT VALUE #( temporary = temporary entity = entity depth = count( val = above sub = `/` ) ) INTO TABLE waiting.
          CONTINUE.
        ENDIF.
      ENDIF.
      DATA(problem) = problem_of( entity = own field = field row = given ).
      IF problem IS NOT INITIAL.
        APPEND VALUE #( prefix = path_below( above = above part = part entity = entity row = row )
                        code = `BAD_REQUEST` message = problem target = field-prop ) TO notes.
      ENDIF.
      IF field-is_key = abap_false.
        IF old IS BOUND.
          ASSIGN COMPONENT field-name OF STRUCTURE old->* TO FIELD-SYMBOL(<old>).
          IF <old> = <value>.
            CONTINUE.
          ENDIF.
        ELSEIF <value> IS INITIAL.
          CONTINUE.
        ENDIF.
        changed = abap_true.
      ENDIF.
      APPEND |{ js( field-prop ) }:{ COND string( WHEN <value> IS INITIAL AND field-is_key = abap_false THEN `null`
                                                  ELSE zcl_acap_json=>literal( field = field raw = <value> ieee754 = abap_false ) ) }| TO members.
    ENDLOOP.

    " only a file that was uploaded into the draft is in it. Without a media type there is no file any more
    LOOP AT own-streams INTO DATA(stream).
      ASSIGN COMPONENT stream-name OF STRUCTURE row->* TO FIELD-SYMBOL(<content>).
      IF <content> IS NOT INITIAL.
        APPEND |{ js( stream-prop ) }:{ js( cl_web_http_utility=>encode_x_base64( <content> ) ) }| TO members.
        changed = abap_true.
      ELSEIF old IS BOUND.
        ASSIGN COMPONENT stream-media_type OF STRUCTURE row->* TO FIELD-SYMBOL(<type>).
        ASSIGN COMPONENT stream-media_type OF STRUCTURE old->* TO FIELD-SYMBOL(<old_type>).
        IF <type> IS INITIAL AND <old_type> IS NOT INITIAL.
          APPEND |{ js( stream-prop ) }:null| TO members.
          changed = abap_true.
        ENDIF.
      ENDIF.
    ENDLOOP.

    DATA(own_path) = COND string( WHEN own-compositions IS NOT INITIAL
                                  THEN path_below( above = above part = part entity = entity row = row ) ).
    LOOP AT own-compositions INTO DATA(composition).
      DATA(child) = final-entities[ name = composition-target ].
      DATA(drafts_below) = children_of( uuid = uuid entity = entity composition = composition row = row is_draft = abap_true ).
      TYPES: BEGIN OF ty_old,
               key  TYPE string,
               row  TYPE REF TO data,
               kept TYPE abap_bool,
             END OF ty_old.
      DATA olds TYPE HASHED TABLE OF ty_old WITH UNIQUE KEY key.
      CLEAR olds.
      IF old IS BOUND.
        LOOP AT children_of( uuid = uuid entity = entity composition = composition row = old is_draft = abap_false ) INTO DATA(one).
          INSERT VALUE #( key = text_of( names = child-keys row = one ) row = one ) INTO TABLE olds.
        ENDLOOP.
      ENDIF.
      DATA(items) = VALUE string_table( ).
      LOOP AT drafts_below INTO DATA(draft_row).
        DATA(key) = text_of( names = child-keys row = draft_row ).
        DATA old_row TYPE REF TO data.
        CLEAR old_row.
        ASSIGN olds[ KEY primary_key key = key ] TO FIELD-SYMBOL(<known>).
        IF sy-subrc = 0.
          old_row = <known>-row.
          <known>-kept = abap_true.
        ENDIF.
        DATA(item) = gather( EXPORTING uuid    = uuid
                                       entity  = child-name
                                       row     = draft_row
                                       old     = old_row
                                       above   = own_path
                                       part    = composition
                             IMPORTING changed = child_changed
                             CHANGING  notes   = notes
                                       places  = places ).
        IF old_row IS NOT BOUND OR child_changed = abap_true.
          APPEND item TO items.
        ENDIF.
      ENDLOOP.
      IF composition-many = abap_false.
        IF items IS NOT INITIAL.
          APPEND |{ js( composition-name ) }:{ items[ 1 ] }| TO members.
          changed = abap_true.
        ELSEIF drafts_below IS INITIAL AND olds IS NOT INITIAL.
          APPEND |{ js( composition-name ) }:null| TO members.
          changed = abap_true.
        ENDIF.
        CONTINUE.
      ENDIF.
      LOOP AT olds INTO DATA(gone) WHERE kept = abap_false.
        DATA(gone_keys) = VALUE string_table( ( `"@removed":{"reason":"deleted"}` ) ).
        LOOP AT child-keys INTO DATA(gone_key).
          ASSIGN COMPONENT gone_key OF STRUCTURE gone-row->* TO FIELD-SYMBOL(<gone>).
          APPEND |{ js( child-fields[ name = gone_key ]-prop ) }:|
              && zcl_acap_json=>literal( field = child-fields[ name = gone_key ] raw = <gone> ieee754 = abap_false ) TO gone_keys.
        ENDLOOP.
        " first, so that what is new cannot meet it
        INSERT |\{{ concat_lines_of( table = gone_keys sep = `,` ) }\}| INTO items INDEX 1.
      ENDLOOP.
      IF items IS NOT INITIAL.
        APPEND |{ js( composition-name && COND string( WHEN old IS BOUND THEN `@delta` ) ) }:[{ concat_lines_of( table = items sep = `,` ) }]| TO members.
        changed = abap_true.
      ENDIF.
    ENDLOOP.
    " a handler can speak of what is written only
    IF changed = abap_true OR old IS NOT BOUND OR part IS INITIAL.
      INSERT VALUE #( name = entity && zcl_acap_query=>key_text( entity = own keys = activator->keys_of( entity = own row = given ) )
                      path = COND #( WHEN own_path IS NOT INITIAL THEN own_path
                                     ELSE path_below( above = above part = part entity = entity row = row ) ) ) INTO TABLE places.
    ENDIF.
    result = |\{{ concat_lines_of( table = members sep = `,` ) }\}|.
  ENDMETHOD.


  METHOD as_error.
    DATA(details) = VALUE zcx_axp_http_error=>ty_details( ).
    LOOP AT notes INTO DATA(note).
      DATA(target) = COND string( WHEN note-target IS NOT INITIAL
                                  THEN `in` && substring_after( val = note-prefix sub = root ) && `/` && note-target ).
      APPEND VALUE #( code = note-code message = note-message target = target ) TO details.
    ENDLOOP.
    IF lines( details ) = 1.
      result = NEW #( status = status code = details[ 1 ]-code message = details[ 1 ]-message target = details[ 1 ]-target ).
    ELSE.
      result = NEW #( status = status code = `BAD_REQUEST` message = |{ lines( details ) } errors| details = details ).
    ENDIF.
  ENDMETHOD.


  METHOD activate.
    DATA(own) = final-entities[ name = entity-name ].
    DATA(draft) = drafts-entities[ name = entity-name && zcl_acap_draft_model=>suffix ].
    DATA(own_keys) = zcl_acap_draft_model=>own_keys( keys ).
    DATA(uuid) = open( entity = entity keys = keys ).
    DATA(row) = writer->fetch( entity = draft keys = own_keys ).
    IF own-etag IS NOT INITIAL AND conditions-if_match IS INITIAL.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 428
                                             code    = `PRECONDITION_REQUIRED`
                                             message = `Send If-Match with the ETag of the draft` ).
    ENDIF.
    zcl_acap_condition=>check( conditions = conditions
                               exists     = abap_true
                               tag        = COND #( WHEN own-etag IS NOT INITIAL
                                                    THEN zcl_acap_json=>etag( fields = own-fields etag_field = own-etag data = row->* ) ) ).
    ASSIGN COMPONENT zcl_acap_draft_model=>has_active OF STRUCTURE row->* TO FIELD-SYMBOL(<has_active>).

    " handlers get a row of the table entity
    DATA seen TYPE REF TO data.
    CREATE DATA seen TYPE (own-source).
    MOVE-CORRESPONDING row->* TO seen->*.
    fire( phase = zif_acap_handler=>phase-before event = zif_acap_handler=>event-save entity = draft row = seen ).
    MOVE-CORRESPONDING seen->* TO row->*.

    DATA old TYPE REF TO data.
    IF <has_active> = abap_true.
      IF activator->hold( entity = own keys = own_keys ) = abap_true.
        old = activator->fetch( entity = own keys = own_keys streams = abap_false ).
      ENDIF.
      IF old IS NOT BOUND.
        RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |The { entity-name } of this draft does not exist any more| ).
      ENDIF.
    ENDIF.

    DATA(root_path) = path_of( entity = entity-name row = row ).
    DATA notes TYPE ty_notes.
    DATA places TYPE ty_places.
    CLEAR: groups, loaded, waiting, numbered.
    DATA(body) = gather( EXPORTING uuid = uuid entity = entity-name row = row old = old above = root_path
                         CHANGING  notes  = notes places = places ).
    IF notes IS INITIAL AND waiting IS NOT INITIAL.
      " the draft is fine as far as this can be said: now its new entities get their numbers
      draw_numbers( ).
      CLEAR places.
      body = gather( EXPORTING uuid = uuid entity = entity-name row = row old = old above = root_path
                     CHANGING  notes  = notes places = places ).
    ENDIF.
    IF notes IS NOT INITIAL.
      pending = VALUE #( uuid = uuid text = to_text( notes ) ).
      RAISE EXCEPTION as_error( notes = notes root = root_path ).
    ENDIF.

    TRY.
        IF old IS BOUND.
          result = activator->update( entity = own keys = own_keys body = zcl_axp_json_tree=>parse( body ) replace = abap_false
                                      conditions = VALUE #( if_match = `*` ) ).
        ELSE.
          result = activator->create( entity = own body = zcl_axp_json_tree=>parse( body ) ).
        ENDIF.
      CATCH zcx_axp_http_error INTO DATA(error).
        IF error->status <> 400 AND error->status <> 409 AND error->status <> 413 AND error->status <> 415 AND error->status <> 422.
          RAISE EXCEPTION error.
        ENDIF.
        " the handler spoke of a property of the entity it was called for, somewhere in the tree
        DATA(path) = VALUE #( places[ name = activator->culprit ]-path DEFAULT root_path ).
        IF error->details IS INITIAL.
          notes = VALUE #( ( prefix = path code = error->code message = error->message target = error->target ) ).
        ELSE.
          notes = VALUE #( FOR detail IN error->details
                           ( prefix = path code = detail-code message = detail-message target = detail-target ) ).
        ENDIF.
        pending = VALUE #( uuid = uuid text = to_text( notes ) ).
        RAISE EXCEPTION as_error( notes = notes root = root_path status = error->status ).
    ENDTRY.
    LOOP AT activator->failed_asserts( ) INTO DATA(finding).
      DATA(checked) = active-entities[ name = finding-entity ].
      DATA(found_at) = finding-entity && zcl_acap_query=>key_text( entity = checked keys = activator->keys_of( entity = checked row = finding-row ) ).
      APPEND VALUE #( prefix  = VALUE #( places[ name = found_at ]-path DEFAULT root_path )
                      code    = zcl_acap_assert=>code
                      message = finding-message
                      target  = finding-target ) TO notes.
    ENDLOOP.
    IF notes IS NOT INITIAL.
      pending = VALUE #( uuid = uuid text = to_text( notes ) ).
      RAISE EXCEPTION as_error( notes = notes root = root_path ).
    ENDIF.
    remove( root = entity-name uuid = uuid ).
    fire( phase = zif_acap_handler=>phase-after event = zif_acap_handler=>event-save entity = draft row = with_numbers( seen ) ).
    result-keys = zcl_acap_draft_model=>flagged( entity = entity keys = result-keys active = abap_true ).
  ENDMETHOD.

ENDCLASS.
