"! Create, update and delete of table entities with ABAP SQL, deep over compositions.
"! It never commits: a refused or failed write is undone when the request ends with an
"! error (AXP rolls back), and $batch decides per change set.
CLASS zcl_acap_write DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_outcome,
        "! 200 for an update, 201 when a row was created
        status TYPE i,
        keys   TYPE zif_acap_url=>ty_keys,
        "! The row as it is now (table entity structure)
        row    TYPE REF TO data,
        etag   TYPE string,
      END OF ty_outcome.

    "! After a handler refused a write: the entity and the key it was called for, such as Tasks(taskNo='0001')
    DATA culprit TYPE string READ-ONLY.

    METHODS constructor
      IMPORTING service  TYPE zif_acap_model=>ty_service
                handlers TYPE zif_acap_handler=>ty_registrations
                request  TYPE REF TO zif_axp_request
                access   TYPE REF TO zcl_acap_access OPTIONAL
                messages TYPE REF TO zcl_acap_messages OPTIONAL
                numbers  TYPE REF TO zif_acap_numbers OPTIONAL
                "! most entities that lists (deep insert, delta) of one request may hold
                max_items TYPE i DEFAULT 10000.

    "! Counts the entries of a list that is about to be written; 413 when the request names too many
    METHODS count_items
      IMPORTING count TYPE i
      RAISING   zcx_axp_http_error.

    "! POST: body is the entity, with child lists for its compositions
    "! Through a navigation (POST Orders('A')/Items): composition, parent and parent_row make the link fields
    "! of the new child those of the parent, whatever the body says
    METHODS create
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                body          TYPE REF TO zif_axp_json_node
                composition   TYPE zif_acap_model=>ty_composition OPTIONAL
                parent        TYPE zif_acap_model=>ty_entity OPTIONAL
                parent_row    TYPE REF TO data OPTIONAL
      RETURNING VALUE(result) TYPE ty_outcome
      RAISING   zcx_axp_http_error.

    "! For a caller that reads a row before it writes it (a delta): where the write will need a lock, takes it
    "! now, so that one read after it is enough. exists: false when the lock showed that there is no such row
    METHODS lock_for_write
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
                event         TYPE string
      RETURNING VALUE(exists) TYPE abap_bool
      RAISING   zcx_axp_http_error.

    "! Locks the row until the request ends, whatever the entity declares. False when there is no such row
    METHODS hold
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
      RETURNING VALUE(exists) TYPE abap_bool
      RAISING   zcx_axp_http_error.

    "! 404 unless the child exists and belongs to this parent (Orders('A')/Items(...))
    METHODS check_child
      IMPORTING parent        TYPE zif_acap_model=>ty_entity
                composition   TYPE zif_acap_model=>ty_composition
                parent_row    TYPE REF TO data
                child         TYPE zif_acap_model=>ty_entity
                child_keys    TYPE zif_acap_url=>ty_keys
                " the child row, when the caller has just read it
                current       TYPE REF TO data OPTIONAL
      RAISING   zcx_axp_http_error.

    "! The keys of the child behind a composition of one: its links name all of them
    METHODS one_keys
      IMPORTING parent        TYPE zif_acap_model=>ty_entity
                composition   TYPE zif_acap_model=>ty_composition
                parent_row    TYPE REF TO data
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_keys
      RAISING   zcx_axp_http_error.

    "! PATCH (replace = false: only what the body names changes) and PUT (replace = true:
    "! what the body leaves out is reset). A child list that is sent replaces the stored one.
    "! A missing entity is created when the entity is declared @upsert.
    METHODS update
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
                body          TYPE REF TO zif_axp_json_node
                replace       TYPE abap_bool
                conditions    TYPE zcl_acap_condition=>ty_request
                " the row of these keys, when the caller has just read it
                current       TYPE REF TO data OPTIONAL
      RETURNING VALUE(result) TYPE ty_outcome
      RAISING   zcx_axp_http_error.

    "! DELETE: the entity and everything below it through compositions
    METHODS delete
      IMPORTING entity     TYPE zif_acap_model=>ty_entity
                keys       TYPE zif_acap_url=>ty_keys
                conditions TYPE zcl_acap_condition=>ty_request
                " the row of these keys, when the caller has just read it
                current    TYPE REF TO data OPTIONAL
      RAISING   zcx_axp_http_error.

    "! 400 when an @assert of a row that was written fails: for the end of the request, when everything is stored.
    "! of_list: the request goes to a collection, so that a message names the entity it is about
    METHODS check_asserts
      IMPORTING of_list TYPE abap_bool DEFAULT abap_false
      RAISING   zcx_axp_http_error.

    "! The same without the error
    METHODS failed_asserts
      RETURNING VALUE(result) TYPE zcl_acap_assert=>ty_findings
      RAISING   zcx_axp_http_error.

    "! The keys of the first row in key order (the row of a singleton); empty if there is none
    METHODS first_keys
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_keys
      RAISING   zcx_axp_http_error.

    "! The row with these keys, or not bound. streams = false leaves the content of the streams out, for a
    "! caller that does not look at it
    METHODS fetch
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
                streams       TYPE abap_bool DEFAULT abap_true
      RETURNING VALUE(result) TYPE REF TO data
      RAISING   zcx_axp_http_error.

    "! The keys of a row, as a URL names them
    METHODS keys_of
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_keys.

    "! Whether a handler of this event would get to see rows of the entity
    METHODS has_handlers
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                event         TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    "! 428 without If-Match on an entity with an ETag, 412 when a precondition does not hold
    METHODS check_match
      IMPORTING entity     TYPE zif_acap_model=>ty_entity
                row        TYPE REF TO data
                conditions TYPE zcl_acap_condition=>ty_request
      RAISING   zcx_axp_http_error.

    "! The columns of the table for a SELECT of whole rows: * or every column but those of the streams
    METHODS columns
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                streams       TYPE abap_bool
      RETURNING VALUE(result) TYPE string.

    CONSTANTS:
      "! What a draft has for a key until @numberrange.late gives it a number: _ and the time in 9 characters, so
      "! that later drafts sort behind earlier ones
      temporary_length TYPE i VALUE 10,
      temporary_prefix TYPE string VALUE `_`.

    "! Puts the next number of the number range into the @numberrange key of the new row
    METHODS number_key
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                row    TYPE REF TO data
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    CLASS-DATA last_temporary TYPE int8.
    CLASS-METHODS temporary_key
      RETURNING VALUE(result) TYPE string.
    DATA service TYPE zif_acap_model=>ty_service.
    DATA handlers TYPE zif_acap_handler=>ty_registrations.
    DATA request TYPE REF TO zif_axp_request.
    DATA access TYPE REF TO zcl_acap_access.
    DATA messages TYPE REF TO zcl_acap_messages.
    DATA numbers TYPE REF TO zif_acap_numbers.
    DATA max_items TYPE i.
    DATA items TYPE i.
    TYPES:
      BEGIN OF ty_owner,
        name        TYPE string,
        owner       TYPE string,
        composition TYPE zif_acap_model=>ty_composition,
      END OF ty_owner.
    DATA owners TYPE HASHED TABLE OF ty_owner WITH UNIQUE KEY name.
    "! the locks this write holds already
    DATA held TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.

    TYPES:
      "! The rows of an entity with @assert that were written. where: the condition on all key fields but the last;
      "! last: the values of the last one, as SQL literals
      BEGIN OF ty_written,
        entity TYPE string,
        where  TYPE string,
        last   TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line,
      END OF ty_written.
    DATA written TYPE SORTED TABLE OF ty_written WITH UNIQUE KEY entity where.
    "! The entity the request goes to, with its key: Projects('P1')
    DATA origin TYPE string.

    METHODS note_written
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                keys   TYPE zif_acap_url=>ty_keys
      RAISING   zcx_axp_http_error.
    "! Tasks(projectId='P1',taskNo='1')/effort, seen from the origin
    METHODS target_of
      IMPORTING finding       TYPE zcl_acap_assert=>ty_finding
                of_list       TYPE abap_bool
      RETURNING VALUE(result) TYPE string.

    TYPES:
      "! A link field that a reference to an entity sets; no value: the field is emptied
      BEGIN OF ty_bind,
        field TYPE string,
        value TYPE REF TO data,
      END OF ty_bind,
      ty_binds TYPE STANDARD TABLE OF ty_bind WITH EMPTY KEY.

    "! Takes Nav@odata.bind (4.0) and Nav: {"@id": ...} (4.01) out of the body and returns the link fields they set
    METHODS take_binds
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                body          TYPE REF TO zif_axp_json_node
      RETURNING VALUE(result) TYPE ty_binds
      RAISING   zcx_axp_http_error.
    METHODS put_binds
      IMPORTING entity   TYPE zif_acap_model=>ty_entity
                binds    TYPE ty_binds
                row      TYPE REF TO data
      CHANGING  provided TYPE string_table
      RAISING   zcx_axp_http_error.

    "! created_*, changed_*: the time and the user of this write
    METHODS stamp
      IMPORTING entity  TYPE zif_acap_model=>ty_entity
                row     TYPE REF TO data
                created TYPE abap_bool.
    "! 400 when a required field has no value
    METHODS check_required
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                row    TYPE REF TO data
      RAISING   zcx_axp_http_error.
    "! @assert.target: 400 when the row names a target that does not exist. An update looks only at links it changes, and
    "! an empty link names nothing
    METHODS check_targets
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                row    TYPE REF TO data
                old    TYPE REF TO data OPTIONAL
      RAISING   zcx_axp_http_error.
    "! @assert.unique: 409 when another row has the same values. As in SQL a row with an empty value never collides
    METHODS check_uniques
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                row    TYPE REF TO data
                old    TYPE REF TO data OPTIONAL
      RAISING   zcx_axp_http_error.
    "! Whether these fields have a value each, and at least one of them another one than before
    METHODS is_new_value
      IMPORTING fields        TYPE string_table
                row           TYPE REF TO data
                old           TYPE REF TO data
      RETURNING VALUE(result) TYPE abap_bool.
    "! The accepted media types, the largest size and the signature check, for each stream this write sets or relabels
    METHODS check_streams
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                row    TYPE REF TO data
                old    TYPE REF TO data OPTIONAL
      RAISING   zcx_axp_http_error.
    METHODS entity_of
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_entity
      RAISING   zcx_axp_http_error.
    METHODS new_row
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE REF TO data.
    "! Runs the handlers of a phase; true when an on handler did the work
    METHODS run
      IMPORTING phase         TYPE string
                event         TYPE string
                entity        TYPE zif_acap_model=>ty_entity
                row           TYPE REF TO data
                old           TYPE REF TO data OPTIONAL
      RETURNING VALUE(result) TYPE abap_bool
      RAISING   zcx_axp_http_error.
    "! Whether a write of the entity has to take a lock. Handlers, and the check of a content against its media
    "! type, judge a row as a whole, or a row together with its siblings, and only the changed columns are
    "! written: two writes at once could store what neither of them saw. An ETag refuses the second update;
    "! without it, the second write has to wait and read what the first one stored
    METHODS needs_lock
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                event         TYPE string
                streams       TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE abap_bool.
    "! The entity that has this one in a composition; an initial owner for none. Looked up once per entity
    METHODS owner_of
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE ty_owner.
    "! Holds what a write of this row has to wait for, until the request ends, by an update that changes nothing:
    "! the row itself, or for a child the root of its compositions (as lock dependent by in RAP), so that writes
    "! of siblings wait too. A second writer waits, and then reads what this one stored.
    "! The row is named by its keys, or is given (a new child, which has no stored row).
    "! fresh: not held before, so what was read earlier may be stale. exists: false when there is no such row
    METHODS lock
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                keys   TYPE zif_acap_url=>ty_keys OPTIONAL
                row    TYPE REF TO data OPTIONAL
      EXPORTING fresh  TYPE abap_bool
                exists TYPE abap_bool
      RAISING   zcx_axp_http_error.
    "! Whether this write looks at or keeps the content of a stream: a PUT, a handler, or a body that names
    "! the stream or its media type (whose signature is then checked)
    METHODS needs_streams
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                body          TYPE REF TO zif_axp_json_node
                replace       TYPE abap_bool
      RETURNING VALUE(result) TYPE abap_bool
      RAISING   zcx_axp_http_error.
    "! The SET clause of an update: the columns that differ from the row that was read, so that two changes of
    "! different properties do not undo each other. replace: every property. always: a column that is set
    "! even when it did not change
    METHODS set_clause
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                old           TYPE REF TO data
                new           TYPE REF TO data
                replace       TYPE abap_bool
                always        TYPE string
      RETURNING VALUE(result) TYPE string_table.
    "! The row, when it exists and the restrict annotation lets the user reach it with this event
    METHODS fetch_own
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
                event         TYPE string
                activity      TYPE string
                streams       TYPE abap_bool DEFAULT abap_true
      RETURNING VALUE(result) TYPE REF TO data
      RAISING   zcx_axp_http_error.
    METHODS insert_entity
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                body          TYPE REF TO zif_axp_json_node
                composition   TYPE zif_acap_model=>ty_composition OPTIONAL
                parent        TYPE zif_acap_model=>ty_entity OPTIONAL
                parent_row    TYPE REF TO data OPTIONAL
                depth         TYPE i DEFAULT 0
      RETURNING VALUE(result) TYPE REF TO data
      RAISING   zcx_axp_http_error.
    METHODS insert_children
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                body   TYPE REF TO zif_axp_json_node
                row    TYPE REF TO data
                depth  TYPE i
                "! compositions of one are written by write_one
                only_many TYPE abap_bool DEFAULT abap_false
      RAISING   zcx_axp_http_error.
    TYPES:
      "! The values of a body that belong to the child behind a composition of one
      BEGIN OF ty_part,
        composition TYPE string,
        node        TYPE REF TO zif_axp_json_node,
      END OF ty_part,
      ty_parts TYPE STANDARD TABLE OF ty_part WITH EMPTY KEY.
    "! Takes the fields of other entities out of the body: Details.sponsor becomes sponsor of the child Details
    METHODS take_paths
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                body          TYPE REF TO zif_axp_json_node
      RETURNING VALUE(result) TYPE ty_parts
      RAISING   zcx_axp_http_error.
    "! Whether there is anything to store: no child is made for values that are all null
    CLASS-METHODS has_values
      IMPORTING node          TYPE REF TO zif_axp_json_node
      RETURNING VALUE(result) TYPE abap_bool
      RAISING   zcx_axp_http_error.
    "! Changes the child behind a composition of one, creates it when there is none, or deletes it (node is null)
    METHODS write_one
      IMPORTING entity      TYPE zif_acap_model=>ty_entity
                composition TYPE zif_acap_model=>ty_composition
                row         TYPE REF TO data
                node        TYPE REF TO zif_axp_json_node
                replace     TYPE abap_bool
                "! the values came from fields of the parent
                paths       TYPE abap_bool DEFAULT abap_false
      RAISING   zcx_axp_http_error.
    TYPES:
      "! name: the entity and its key; row: what a replaced child held
      BEGIN OF ty_replaced,
        name TYPE string,
        row  TYPE REF TO data,
      END OF ty_replaced.
    "! The children that a list of the request replaces, when their entity has hidden columns: one that is sent
    "! again with the same key keeps those
    DATA replaced TYPE HASHED TABLE OF ty_replaced WITH UNIQUE KEY name.
    METHODS copy_hidden
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                from   TYPE REF TO data
                to     TYPE REF TO data.
    METHODS remember_children
      IMPORTING entity      TYPE zif_acap_model=>ty_entity
                composition TYPE zif_acap_model=>ty_composition
                row         TYPE REF TO data
      RAISING   zcx_axp_http_error.
    "! The children of an update: a list replaces the stored one, an object changes the one child. parts: what
    "! take_paths found
    METHODS replace_children
      IMPORTING entity  TYPE zif_acap_model=>ty_entity
                body    TYPE REF TO zif_axp_json_node
                row     TYPE REF TO data
                replace TYPE abap_bool
                parts   TYPE ty_parts
      RAISING   zcx_axp_http_error.
    METHODS delete_children
      IMPORTING entity      TYPE zif_acap_model=>ty_entity
                composition TYPE zif_acap_model=>ty_composition
                row         TYPE REF TO data
      RAISING   zcx_axp_http_error.
    METHODS remove_row
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                row    TYPE REF TO data
      RAISING   zcx_axp_http_error.
    "! The field whose old value must still be there when the row is written: the ETag, or the time of the change
    "! when If-Unmodified-Since was what allowed the write; empty for none
    METHODS guard_field
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                conditions    TYPE zcl_acap_condition=>ty_request
      RETURNING VALUE(result) TYPE string.
    METHODS bump_etag
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                row    TYPE REF TO data.
    METHODS link_where
      IMPORTING parent        TYPE zif_acap_model=>ty_entity
                composition   TYPE zif_acap_model=>ty_composition
                row           TYPE REF TO data
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS conflict
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_write IMPLEMENTATION.

  METHOD constructor.
    me->service = service.
    me->max_items = max_items.
    me->handlers = handlers.
    me->request = request.
    me->access = COND #( WHEN access IS BOUND THEN access ELSE NEW zcl_acap_access( ) ).
    me->messages = COND #( WHEN messages IS BOUND THEN messages ELSE NEW zcl_acap_messages( ) ).
    me->numbers = COND #( WHEN numbers IS BOUND THEN numbers ELSE NEW zcl_acap_numbers( ) ).
  ENDMETHOD.


  METHOD note_written.
    IF entity-asserts IS INITIAL.
      RETURN.
    ENDIF.
    DATA(first) = VALUE zif_acap_url=>ty_keys( FOR name IN entity-keys TO lines( entity-keys ) - 1 ( keys[ field = name ] ) ).
    DATA(where) = zcl_acap_query=>where_key( entity = entity keys = first ).
    READ TABLE written ASSIGNING FIELD-SYMBOL(<group>) WITH TABLE KEY entity = entity-name where = where.
    IF sy-subrc <> 0.
      INSERT VALUE #( entity = entity-name where = where ) INTO TABLE written ASSIGNING <group>.
    ENDIF.
    DATA(last) = entity-keys[ lines( entity-keys ) ].
    INSERT zcl_acap_query=>sql_literal( field = entity-fields[ name = last ] key = keys[ field = last ] ) INTO TABLE <group>-last.
  ENDMETHOD.


  METHOD failed_asserts.
    " as many rows as one statement takes; most requests need one for each entity
    CONSTANTS block TYPE i VALUE 500.
    LOOP AT written INTO DATA(group) GROUP BY ( entity = group-entity ) INTO DATA(name).
      DATA(entity) = entity_of( name-entity ).
      DATA(last) = entity-keys[ lines( entity-keys ) ].
      DATA(conditions) = VALUE string_table( ).
      DATA(count) = 0.
      LOOP AT GROUP name INTO DATA(member).
        DATA(values) = VALUE string_table( ).
        LOOP AT member-last INTO DATA(value).
          DATA(is_last) = xsdbool( sy-tabix = lines( member-last ) ).
          APPEND value TO values.
          count = count + 1.
          IF count < block AND is_last = abap_false.
            CONTINUE.
          ENDIF.
          APPEND |( { COND string( WHEN member-where IS NOT INITIAL THEN |{ member-where } AND | ) }|
              && |{ last } IN ( { concat_lines_of( table = values sep = `, ` ) } ) )| TO conditions.
          CLEAR values.
          IF count >= block.
            APPEND LINES OF zcl_acap_assert=>failures( service = service entity = entity
                                                   where   = concat_lines_of( table = conditions sep = ` OR ` ) ) TO result.
            CLEAR: conditions, count.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
      IF conditions IS NOT INITIAL.
        APPEND LINES OF zcl_acap_assert=>failures( service = service entity = entity
                                               where   = concat_lines_of( table = conditions sep = ` OR ` ) ) TO result.
      ENDIF.
    ENDLOOP.
    CLEAR written.
  ENDMETHOD.


  METHOD check_asserts.
    DATA(findings) = failed_asserts( ).
    IF findings IS INITIAL.
      RETURN.
    ENDIF.
    DATA(details) = VALUE zcx_axp_http_error=>ty_details( FOR finding IN findings
      ( code = zcl_acap_assert=>code message = finding-message target = target_of( finding = finding of_list = of_list ) ) ).
    IF lines( details ) = 1.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 400
                                             code    = details[ 1 ]-code
                                             message = details[ 1 ]-message
                                             target  = details[ 1 ]-target ).
    ENDIF.
    RAISE EXCEPTION NEW zcx_axp_http_error( status  = 400
                                           code    = zcl_acap_assert=>code
                                           message = |{ lines( details ) } errors|
                                           details = details ).
  ENDMETHOD.


  METHOD target_of.
    DATA(entity) = service-entities[ name = finding-entity ].
    DATA(row) = finding-row.
    DATA(absolute) = entity-name && zcl_acap_query=>key_text( entity = entity keys = keys_of( entity = entity row = row ) ) && `/` && finding-target.
    result = finding-target.
    IF of_list = abap_true.
      result = absolute.
      RETURN.
    ENDIF.
    " up the compositions to where the request started
    DO 5 TIMES.
      DATA(keys) = zcl_acap_query=>key_text( entity = entity keys = keys_of( entity = entity row = row ) ).
      IF entity-name && keys = origin.
        RETURN.
      ENDIF.
      DATA(above) = owner_of( entity-name ).
      IF above-owner IS INITIAL.
        EXIT.
      ENDIF.
      result = |{ above-composition-name }{ COND string( WHEN above-composition-many = abap_true THEN keys ) }/{ result }|.
      entity = service-entities[ name = above-owner ].
      DATA(parent_row) = new_row( entity ).
      LOOP AT above-composition-links INTO DATA(link).
        ASSIGN COMPONENT link-child_field OF STRUCTURE row->* TO FIELD-SYMBOL(<child>).
        ASSIGN COMPONENT link-parent_field OF STRUCTURE parent_row->* TO FIELD-SYMBOL(<parent>).
        <parent> = <child>.
      ENDLOOP.
      row = parent_row.
    ENDDO.
    result = absolute.
  ENDMETHOD.


  METHOD count_items.
    items = items + count.
    IF items > max_items.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 413
                                             code    = `PAYLOAD_TOO_LARGE`
                                             message = |One request may write { max_items } entities in lists; send several requests| ).
    ENDIF.
  ENDMETHOD.


  METHOD take_binds.
    LOOP AT entity-compositions INTO DATA(owned).
      IF body->has( owned-name && `@odata.bind` ).
        RAISE EXCEPTION NEW zcx_axp_http_error(
          status  = 501
          code    = `NOT_IMPLEMENTED`
          message = |{ owned-name } is a composition: its entities belong to their parent and cannot be bound| ).
      ENDIF.
    ENDLOOP.
    LOOP AT entity-associations INTO DATA(association) WHERE owned = abap_false.
      DATA(annotated) = association-name && `@odata.bind`.
      DATA(member) = COND string( WHEN body->has( annotated ) THEN annotated
                                  WHEN body->has( association-name ) THEN association-name ).
      IF member IS INITIAL.
        CONTINUE.
      ENDIF.
      DATA(value) = body->get( member ).
      body->remove( member ).
      DATA(url) = ``.
      IF value->get_kind( ) = zif_axp_json_node=>kind-string AND member = annotated.
        url = value->as_string( ).
      ELSEIF value->get_kind( ) = zif_axp_json_node=>kind-object AND member = association-name.
        DATA(id_name) = COND string( WHEN value->has( `@id` ) THEN `@id` WHEN value->has( `@odata.id` ) THEN `@odata.id` ).
        IF id_name IS INITIAL OR value->size( ) <> 1.
          RAISE EXCEPTION NEW zcx_axp_http_error(
            status  = 501
            code    = `NOT_IMPLEMENTED`
            message = |{ association-name } takes a reference \{"@id": ...\}: it cannot be created or changed here| ).
        ENDIF.
        url = value->get( id_name )->as_string( ).
      ELSEIF value->get_kind( ) <> zif_axp_json_node=>kind-null.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ member } takes a reference to an entity or null| ).
      ENDIF.

      DATA(target) = entity_of( association-target ).
      DATA found TYPE REF TO data.
      CLEAR found.
      IF url IS NOT INITIAL.
        access->check( entity = target activity = zcl_acap_access=>activity-read ).
        " with drafts a client says which one it means: Categories(categoryId='HW',IsActiveEntity=true). The model that
        " writes does not know that key. A reference leads to an active entity, or inside a tree of compositions to a draft
        DATA(of_draft) = abap_false.
        DATA(draft_name) = target-name && zcl_acap_draft_model=>suffix.
        IF contains( val = url pcre = `[(,]IsActiveEntity=false[,)]` ).
          LOOP AT service-entities INTO DATA(above).
            IF line_exists( above-compositions[ target = draft_name ] ).
              of_draft = abap_true.
            ENDIF.
          ENDLOOP.
        ENDIF.
        DATA(plain_url) = url.
        IF NOT line_exists( target-fields[ prop = `IsActiveEntity` ] ).
          plain_url = replace( val  = replace( val = url pcre = `,?IsActiveEntity=(true|false)(?=([^']*'[^']*')*[^']*$)` with = `` )
                               sub  = `(,` with = `(` ).
        ENDIF.
        DATA(target_keys) = zcl_acap_delta=>url_keys( url = plain_url entity = target service = service ).
        IF of_draft = abap_true.
          target = entity_of( draft_name ).
        ENDIF.
        found = fetch( entity = target keys = target_keys streams = abap_false ).
        IF found IS BOUND AND of_draft = abap_true.
          " only drafts of the user
          ASSIGN COMPONENT zcl_acap_draft_model=>uuid OF STRUCTURE found->* TO FIELD-SYMBOL(<uuid>).
          DATA(user) = cl_abap_context_info=>get_user_technical_name( ).
          SELECT SINGLE @abap_true FROM zacap_draft_adm WHERE draftuuid = @<uuid> AND created_by = @user INTO @DATA(own).
          IF sy-subrc <> 0.
            CLEAR found.
          ENDIF.
        ENDIF.
        " a row the user may not read cannot be referred to
        IF found IS BOUND AND access->sees( entity = target service = service
                                            where  = zcl_acap_query=>where_key( entity = target keys = target_keys ) ) = abap_false.
          CLEAR found.
        ENDIF.
        IF found IS NOT BOUND.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ url } does not exist| target = association-name ).
        ENDIF.
      ENDIF.
      LOOP AT association-links INTO DATA(link).
        DATA(bind) = VALUE ty_bind( field = link-parent_field ).
        IF found IS BOUND.
          ASSIGN COMPONENT link-child_field OF STRUCTURE found->* TO FIELD-SYMBOL(<source>).
          CREATE DATA bind-value LIKE <source>.
          ASSIGN bind-value->* TO FIELD-SYMBOL(<copy>).
          <copy> = <source>.
        ENDIF.
        APPEND bind TO result.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD take_paths.
    LOOP AT entity-fields INTO DATA(field) WHERE via IS NOT INITIAL.
      IF NOT body->has( field-prop ).
        CONTINUE.
      ENDIF.
      IF body->has( field-via ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ field-prop } is a field of { field-via }: send one of the two, not both| target = field-prop ).
      ENDIF.
      READ TABLE result INTO DATA(part) WITH KEY composition = field-via.
      IF sy-subrc <> 0.
        part = VALUE #( composition = field-via node = zcl_axp_json_tree=>parse( `{}` ) ).
        APPEND part TO result.
      ENDIF.
      IF part-node->has( field-via_prop ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ field-prop } stands for { field-via }/{ field-via_prop }, which the body sets twice| target = field-prop ).
      ENDIF.
      part-node->set( name = field-via_prop value = body->get( field-prop ) ).
      body->remove( field-prop ).
    ENDLOOP.
  ENDMETHOD.


  METHOD has_values.
    LOOP AT node->names( ) INTO DATA(name).
      IF node->get( name )->get_kind( ) <> zif_axp_json_node=>kind-null.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD one_keys.
    DATA(child) = entity_of( composition-target ).
    DATA(child_row) = new_row( child ).
    LOOP AT composition-links INTO DATA(link).
      ASSIGN COMPONENT link-parent_field OF STRUCTURE parent_row->* TO FIELD-SYMBOL(<from>).
      ASSIGN COMPONENT link-child_field OF STRUCTURE child_row->* TO FIELD-SYMBOL(<to>).
      <to> = <from>.
    ENDLOOP.
    result = keys_of( entity = child row = child_row ).
  ENDMETHOD.


  METHOD write_one.
    DATA(kind) = node->get_kind( ).
    IF kind = zif_axp_json_node=>kind-null.
      delete_children( entity = entity composition = composition row = row ).
      RETURN.
    ENDIF.
    IF kind <> zif_axp_json_node=>kind-object.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ composition-name } must be an object or null|
                                                      target  = composition-name ).
    ENDIF.
    DATA(child) = entity_of( composition-target ).
    DATA(keys) = one_keys( parent = entity composition = composition parent_row = row ).
    DATA(stored) = fetch( entity = child keys = keys streams = abap_false ).
    IF stored IS NOT BOUND.
      IF paths = abap_false OR has_values( node ) = abap_true.
        count_items( 1 ).
        insert_entity( entity = child body = node composition = composition parent = entity parent_row = row depth = 1 ).
      ENDIF.
      RETURN.
    ENDIF.
    " the links come from the parent, whatever the body says
    LOOP AT composition-links INTO DATA(link).
      DATA(prop) = child-fields[ name = link-child_field ]-prop.
      IF node->has( prop ).
        node->remove( prop ).
      ENDIF.
    ENDLOOP.
    count_items( 1 ).
    " the If-Match of the parent covers its children
    update( entity = child keys = keys body = node replace = replace conditions = VALUE #( if_match = `*` ) current = stored ).
  ENDMETHOD.


  METHOD put_binds.
    LOOP AT binds INTO DATA(bind).
      DATA(field) = entity-fields[ name = bind-field ].
      ASSIGN COMPONENT bind-field OF STRUCTURE row->* TO FIELD-SYMBOL(<target>).
      IF field-read_only = abap_true.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ field-prop } is read only| target = field-prop ).
      ENDIF.
      IF bind-value IS NOT BOUND.
        IF field-is_key = abap_true.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ field-prop } is a key: the reference cannot be removed| ).
        ENDIF.
        CLEAR <target>.
      ELSE.
        ASSIGN bind-value->* TO FIELD-SYMBOL(<value>).
        " the body named the field and the entity: they have to agree
        IF line_exists( provided[ table_line = bind-field ] ) AND <target> <> <value>.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |{ field-prop } does not match the entity that is referred to| target = field-prop ).
        ENDIF.
        <target> = <value>.
      ENDIF.
      APPEND bind-field TO provided.
    ENDLOOP.
  ENDMETHOD.


  METHOD temporary_key.
    DATA(since) = utclong_diff( high = utclong_current( ) low = CONV utclong( `2020-01-01 00:00:00.0000000` ) ).
    " steps of 10 microseconds: 9 digits of base 36 last until 2052
    DATA(steps) = CONV int8( trunc( since * 100000 ) ).
    IF steps <= last_temporary.
      steps = last_temporary + 1.
    ENDIF.
    last_temporary = steps.
    DO temporary_length - 1 TIMES.
      result = substring( val = `0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ` off = CONV i( steps MOD 36 ) len = 1 ) && result.
      steps = steps DIV 36.
    ENDDO.
    result = temporary_prefix && result.
  ENDMETHOD.


  METHOD number_key.
    DATA(field) = entity-fields[ name = entity-number_field ].
    DATA(subobject) = entity-number_subobject.
    IF entity-number_sub_field IS NOT INITIAL.
      ASSIGN COMPONENT entity-number_sub_field OF STRUCTURE row->* TO FIELD-SYMBOL(<subobject>).
      subobject = |{ <subobject> }|.
    ENDIF.
    DATA(digits) = replace( val = numbers->next( object = entity-number_object interval = entity-number_interval subobject = subobject )
                            pcre = `^0+` with = `` ).
    ASSIGN COMPONENT entity-number_field OF STRUCTURE row->* TO FIELD-SYMBOL(<key>).
    IF field-edm = `Edm.String`.
      IF strlen( digits ) > field-length.
        RAISE EXCEPTION zcx_axp_http_error=>internal(
          message = |Number { digits } of { entity-number_object } does not fit into { field-prop }| ).
      ENDIF.
      " leading zeros up to the length of the field, as SAP numbers have them
      <key> = |{ digits WIDTH = field-length ALIGN = RIGHT PAD = '0' }|.
    ELSE.
      TRY.
          <key> = EXACT #( CONV decfloat34( digits ) ).
        CATCH cx_sy_conversion_error cx_sy_arithmetic_error.
          RAISE EXCEPTION zcx_axp_http_error=>internal(
            message = |Number { digits } of { entity-number_object } does not fit into { field-prop }| ).
      ENDTRY.
    ENDIF.
  ENDMETHOD.


  METHOD stamp.
    DATA(now) = utclong_current( ).
    DATA(user) = cl_abap_context_info=>get_user_technical_name( ).
    IF created = abap_true.
      IF entity-created_at IS NOT INITIAL.
        ASSIGN COMPONENT entity-created_at OF STRUCTURE row->* TO FIELD-SYMBOL(<created_at>).
        <created_at> = now.
      ENDIF.
      IF entity-created_by IS NOT INITIAL.
        ASSIGN COMPONENT entity-created_by OF STRUCTURE row->* TO FIELD-SYMBOL(<created_by>).
        <created_by> = user.
      ENDIF.
    ENDIF.
    DATA(changed_at) = COND string( WHEN entity-hidden_changed_at IS INITIAL THEN entity-changed_at ELSE entity-hidden_changed_at ).
    IF changed_at IS NOT INITIAL.
      ASSIGN COMPONENT changed_at OF STRUCTURE row->* TO FIELD-SYMBOL(<changed_at>).
      <changed_at> = now.
    ENDIF.
    IF entity-changed_by IS NOT INITIAL.
      ASSIGN COMPONENT entity-changed_by OF STRUCTURE row->* TO FIELD-SYMBOL(<changed_by>).
      <changed_by> = user.
    ENDIF.
  ENDMETHOD.


  METHOD check_required.
    " every missing value is reported, each with the property it is about
    DATA details TYPE zcx_axp_http_error=>ty_details.
    LOOP AT entity-required INTO DATA(name).
      ASSIGN COMPONENT name OF STRUCTURE row->* TO FIELD-SYMBOL(<value>).
      IF sy-subrc = 0 AND <value> IS INITIAL.
        DATA(field) = entity-fields[ name = name ].
        APPEND VALUE #( code    = `BAD_REQUEST`
                        message = COND #( WHEN field-required_text IS NOT INITIAL THEN field-required_text ELSE |{ field-prop } is required| )
                        target  = field-prop ) TO details.
      ENDIF.
    ENDLOOP.
    IF lines( details ) = 1.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = details[ 1 ]-message target = details[ 1 ]-target ).
    ELSEIF lines( details ) > 1.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 400
                                             code    = `BAD_REQUEST`
                                             message = |{ lines( details ) } values are missing|
                                             details = details ).
    ENDIF.
  ENDMETHOD.


  METHOD is_new_value.
    LOOP AT fields INTO DATA(name).
      ASSIGN COMPONENT name OF STRUCTURE row->* TO FIELD-SYMBOL(<value>).
      IF sy-subrc <> 0 OR <value> IS INITIAL.
        result = abap_false.
        RETURN.
      ENDIF.
      IF old IS NOT BOUND.
        result = abap_true.
        CONTINUE.
      ENDIF.
      ASSIGN COMPONENT name OF STRUCTURE old->* TO FIELD-SYMBOL(<before>).
      IF <value> <> <before>.
        result = abap_true.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD check_targets.
    LOOP AT entity-associations INTO DATA(association) WHERE checked = abap_true.
      DATA(target) = entity_of( association-target ).
      " a link between entities with drafts also names IsActiveEntity, which is no column of the table
      DATA(own) = association.
      CLEAR own-links.
      LOOP AT association-links INTO DATA(link).
        IF VALUE #( target-fields[ name = link-child_field ]-of_draft OPTIONAL ) = abap_false.
          APPEND link TO own-links.
        ENDIF.
      ENDLOOP.
      IF is_new_value( fields = VALUE #( FOR one IN own-links ( one-parent_field ) ) row = row old = old ) = abap_false.
        CONTINUE.
      ENDIF.
      DATA(where) = link_where( parent = entity composition = own row = row ).
      DATA found TYPE i.
      IF target-view-condition IS NOT INITIAL.
        " what the projection leaves out does not exist
        found = zcl_acap_query=>count_rows( entity = target
                                            extra  = COND #( WHEN target-draft IS INITIAL THEN where
                                                             ELSE |{ where } AND isactiveentity = 'X'| ) ).
      ELSE.
        SELECT COUNT( * ) FROM (target-source) WHERE (where) INTO @found.
      ENDIF.
      IF found = 0.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = COND #( WHEN association-checked_text IS NOT INITIAL THEN association-checked_text ELSE `Value doesn't exist` )
          target  = entity-fields[ name = own-links[ lines( own-links ) ]-parent_field ]-prop ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD check_uniques.
    LOOP AT entity-uniques INTO DATA(unique).
      IF is_new_value( fields = unique-fields row = row old = old ) = abap_false.
        CONTINUE.
      ENDIF.
      " the values are host variables of the statement, so any type of column will do
      ASSIGN row->* TO FIELD-SYMBOL(<row>) ##NEEDED.
      DATA(same) = VALUE string_table( FOR name IN unique-fields ( |{ name } = @<row>-{ name }| ) ).
      DATA(itself) = VALUE string_table( FOR key IN entity-keys ( |{ key } = @<row>-{ key }| ) ).
      DATA(where) = |{ concat_lines_of( table = same sep = ` AND ` ) } AND NOT ( { concat_lines_of( table = itself sep = ` AND ` ) } )|.
      SELECT COUNT( * ) FROM (entity-source) WHERE (where) INTO @DATA(found).
      IF found > 0.
        DATA(props) = VALUE string_table( FOR name IN unique-fields ( entity-fields[ name = name ]-prop ) ).
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 409
                                               code    = `UNIQUE_CONSTRAINT_VIOLATION`
                                               message = |There is another row of { entity-name } with the same { concat_lines_of( table = props sep = `, ` ) }|
                                               target  = props[ 1 ] ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD check_streams.
    LOOP AT entity-streams INTO DATA(stream).
      ASSIGN COMPONENT stream-name OF STRUCTURE row->* TO FIELD-SYMBOL(<content>).
      ASSIGN COMPONENT stream-media_type OF STRUCTURE row->* TO FIELD-SYMBOL(<type>).
      IF old IS BOUND.
        " content stored before a rule was declared does not block a change of other fields
        ASSIGN COMPONENT stream-name OF STRUCTURE old->* TO FIELD-SYMBOL(<old_content>).
        ASSIGN COMPONENT stream-media_type OF STRUCTURE old->* TO FIELD-SYMBOL(<old_type>).
        IF <content> = <old_content> AND <type> = <old_type>.
          CONTINUE.
        ENDIF.
      ENDIF.
      zcl_acap_media=>check( content    = <content>
                             media_type = |{ <type> }|
                             accept     = stream-accept
                             max_size   = stream-max_size
                             property   = stream-prop ).
    ENDLOOP.
  ENDMETHOD.


  METHOD conflict.
    result = NEW zcx_axp_http_error( status = 409 code = `CONFLICT` message = message ).
  ENDMETHOD.


  METHOD entity_of.
    READ TABLE service-entities INTO result WITH KEY name = name.
    IF sy-subrc <> 0.
      RAISE EXCEPTION zcx_axp_http_error=>internal( message = |Entity { name } is not in the service| ).
    ENDIF.
  ENDMETHOD.


  METHOD new_row.
    CREATE DATA result TYPE (entity-source).
  ENDMETHOD.


  METHOD keys_of.
    LOOP AT entity-keys INTO DATA(key_name).
      DATA(field) = entity-fields[ name = key_name ].
      ASSIGN COMPONENT key_name OF STRUCTURE row->* TO FIELD-SYMBOL(<value>).
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      DATA(text) = |{ <value> }|.
      CASE field-edm.
        WHEN `Edm.Date`.
          text = substring( val = text len = 4 ) && `-` && substring( val = text off = 4 len = 2 ) && `-`
              && substring( val = text off = 6 len = 2 ).
          APPEND VALUE #( field = key_name literal = text is_string = abap_false ) TO result.
        WHEN `Edm.TimeOfDay`.
          text = substring( val = text len = 2 ) && `:` && substring( val = text off = 2 len = 2 ) && `:` && substring( val = text off = 4 len = 2 ).
          APPEND VALUE #( field = key_name literal = text is_string = abap_false ) TO result.
        WHEN `Edm.DateTimeOffset`.
          text = replace( val = text sub = ` ` with = `T` ) && `Z`.
          APPEND VALUE #( field = key_name literal = text is_string = abap_false ) TO result.
        WHEN `Edm.String`.
          APPEND VALUE #( field = key_name literal = text is_string = abap_true ) TO result.
        WHEN `Edm.Boolean`.
          APPEND VALUE #( field = key_name literal = COND #( WHEN <value> = abap_true THEN `true` ELSE `false` ) ) TO result.
        WHEN `Edm.Guid`.
          " 32 hex digits to the written form 8-4-4-4-12 in small letters
          text = to_lower( text ).
          IF strlen( text ) = 32.
            text = substring( val = text len = 8 ) && `-` && substring( val = text off = 8 len = 4 ) && `-`
                && substring( val = text off = 12 len = 4 ) && `-` && substring( val = text off = 16 len = 4 ) && `-`
                && substring( val = text off = 20 ).
          ENDIF.
          APPEND VALUE #( field = key_name literal = text is_string = abap_false ) TO result.
        WHEN OTHERS.
          APPEND VALUE #( field = key_name literal = text is_string = abap_false ) TO result.
      ENDCASE.
    ENDLOOP.
  ENDMETHOD.


  METHOD first_keys.
    DATA rows TYPE REF TO data.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    CREATE DATA rows TYPE STANDARD TABLE OF (entity-source).
    ASSIGN rows->* TO <rows>.
    DATA(order) = concat_lines_of( table = entity-keys sep = `, ` ).
    IF entity-view-condition IS NOT INITIAL.
      DATA(visible) = zcl_acap_query=>select_rows( entity = entity names = entity-keys where = `` order = order rows = 1 skip = 0 ).
      FIELD-SYMBOLS <visible> TYPE STANDARD TABLE.
      ASSIGN visible->* TO <visible>.
      MOVE-CORRESPONDING <visible> TO <rows>.
    ELSE.
      SELECT * FROM (entity-source) ORDER BY (order) INTO CORRESPONDING FIELDS OF TABLE @<rows> UP TO 1 ROWS.
    ENDIF.
    IF <rows> IS INITIAL.
      RETURN.
    ENDIF.
    DATA(row) = new_row( entity ).
    ASSIGN row->* TO FIELD-SYMBOL(<row>).
    <row> = <rows>[ 1 ].
    result = keys_of( entity = entity row = row ).
  ENDMETHOD.


  METHOD lock_for_write.
    exists = abap_true.
    IF needs_lock( entity = entity event = event ) = abap_true.
      lock( EXPORTING entity = entity keys = keys IMPORTING exists = exists ).
    ENDIF.
  ENDMETHOD.


  METHOD hold.
    lock( EXPORTING entity = entity keys = keys IMPORTING exists = exists ).
  ENDMETHOD.


  METHOD needs_lock.
    IF event = zif_acap_handler=>event-update.
      result = xsdbool( entity-etag IS INITIAL
                        AND ( has_handlers( entity = entity event = event ) = abap_true
                              OR ( entity-streams IS NOT INITIAL AND streams = abap_true ) ) ).
      RETURN.
    ENDIF.
    " a create or a delete has no row of its own to hold: only the root of a child can make it wait
    IF entity-etag IS INITIAL AND has_handlers( entity = entity event = event ) = abap_true.
      result = xsdbool( owner_of( entity-name )-owner IS NOT INITIAL ).
    ENDIF.
  ENDMETHOD.


  METHOD owner_of.
    READ TABLE owners INTO result WITH TABLE KEY name = name.
    IF sy-subrc = 0.
      RETURN.
    ENDIF.
    result-name = name.
    LOOP AT service-entities ASSIGNING FIELD-SYMBOL(<candidate>) WHERE name <> name.
      READ TABLE <candidate>-compositions INTO result-composition WITH KEY target = name.
      IF sy-subrc = 0.
        result-owner = <candidate>-name.
        EXIT.
      ENDIF.
    ENDLOOP.
    INSERT result INTO TABLE owners.
  ENDMETHOD.


  METHOD lock.
    fresh = abap_false.
    exists = abap_true.
    DATA(top) = REF #( entity ).
    DATA(top_keys) = keys.
    DATA(values) = row.
    " up the compositions to the root, by the link fields
    DO 5 TIMES.
      DATA(above_top) = owner_of( top->name ).
      IF above_top-owner IS INITIAL.
        EXIT.
      ENDIF.
      " a link field that is not among the keys has to be read from the row
      LOOP AT above_top-composition-links INTO DATA(link).
        IF values IS NOT BOUND AND NOT line_exists( top_keys[ field = link-child_field ] ).
          values = fetch( entity = top->* keys = top_keys streams = abap_false ).
          IF values IS NOT BOUND.
            exists = abap_false.
            RETURN.
          ENDIF.
        ENDIF.
      ENDLOOP.
      IF values IS BOUND.
        DATA(linking) = top->*.
        linking-keys = VALUE #( FOR field IN above_top-composition-links ( field-child_field ) ).
        top_keys = keys_of( entity = linking row = values ).
      ENDIF.
      DATA(above) = VALUE zif_acap_url=>ty_keys( ).
      LOOP AT above_top-composition-links INTO link.
        DATA(key) = top_keys[ field = link-child_field ].
        key-field = link-parent_field.
        APPEND key TO above.
      ENDLOOP.
      top = REF #( service-entities[ name = above_top-owner ] ).
      top_keys = above.
      CLEAR values.
    ENDDO.

    DATA(where) = zcl_acap_query=>where_key( entity = top->* keys = top_keys ).
    DATA(name) = |{ top->source } { where }|.
    IF line_exists( held[ table_line = name ] ).
      RETURN.
    ENDIF.
    " an entity of keys only has nothing to lock with, and nothing to update
    DATA(columns) = VALUE string_table( ( VALUE #( top->fields[ virtual = abap_false is_key = abap_false path = `` ]-name OPTIONAL ) ) ).
    IF columns[ 1 ] IS INITIAL.
      " only the keys are exposed: a hidden column does as well
      columns = VALUE #( FOR hidden IN top->hidden WHERE ( type_kind <> cl_abap_typedescr=>typekind_xstring
                                                           AND type_kind <> cl_abap_typedescr=>typekind_string ) ( hidden-name ) ).
    ENDIF.
    LOOP AT columns INTO DATA(column).
      DATA(unchanged) = |{ column } = { to_upper( top->source ) }~{ column }|.
      UPDATE (top->source) SET (unchanged) WHERE (where).
      IF sy-dbcnt > 0.
        INSERT name INTO TABLE held.
        fresh = abap_true.
      ELSEIF top->name = entity-name.
        exists = abap_false.
      ENDIF.
      EXIT.
    ENDLOOP.
  ENDMETHOD.


  METHOD columns.
    IF streams = abap_true OR entity-streams IS INITIAL.
      result = `*`.
      RETURN.
    ENDIF.
    DATA(structure) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_name( to_upper( entity-source ) ) ).
    LOOP AT structure->get_included_view( ) INTO DATA(component).
      DATA(name) = to_upper( component-name ).
      DATA(is_stream) = abap_false.
      LOOP AT entity-streams INTO DATA(stream).
        IF to_upper( stream-name ) = name.
          is_stream = abap_true.
        ENDIF.
      ENDLOOP.
      IF is_stream = abap_false.
        result = result && COND string( WHEN result IS NOT INITIAL THEN `, ` ) && name.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD has_handlers.
    LOOP AT handlers INTO DATA(registration).
      IF to_lower( registration-entity ) = to_lower( entity-name )
          AND ( registration-event IS INITIAL OR registration-event = event ).
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD needs_streams.
    result = xsdbool( replace = abap_true OR has_handlers( entity = entity event = zif_acap_handler=>event-update ) = abap_true ).
    LOOP AT entity-streams INTO DATA(stream).
      IF body->has( stream-prop )
          OR ( stream-media_type IS NOT INITIAL AND body->has( VALUE string( entity-fields[ name = stream-media_type ]-prop OPTIONAL ) ) ).
        result = abap_true.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD set_clause.
    DATA(structure) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_data( new->* ) ).
    LOOP AT structure->get_included_view( ) INTO DATA(component).
      DATA(name) = to_upper( component-name ).
      DATA(is_key) = abap_false.
      LOOP AT entity-keys INTO DATA(key_name).
        IF to_upper( key_name ) = name.
          is_key = abap_true.
        ENDIF.
      ENDLOOP.
      IF is_key = abap_true.
        CONTINUE.
      ENDIF.
      ASSIGN COMPONENT name OF STRUCTURE old->* TO FIELD-SYMBOL(<before>).
      ASSIGN COMPONENT name OF STRUCTURE new->* TO FIELD-SYMBOL(<after>).
      DATA(write) = xsdbool( <before> <> <after> OR name = to_upper( always ) ).
      IF write = abap_false AND replace = abap_true.
        " a property, but not a stream: those are no part of what a PUT replaces
        LOOP AT entity-fields INTO DATA(field) WHERE virtual = abap_false.
          IF to_upper( field-name ) = name.
            write = abap_true.
          ENDIF.
        ENDLOOP.
      ENDIF.
      IF write = abap_true.
        APPEND |{ name } = @<new>-{ name }| TO result.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD fetch.
    DATA(what) = columns( entity = entity streams = streams ).
    DATA(where) = zcl_acap_query=>where_key( entity = entity keys = keys ).
    DATA rows TYPE REF TO data.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    " its key is not in the table alone; nobody writes this row back
    IF entity-multiplied = abap_true OR entity-draft-sql IS NOT INITIAL.
      rows = zcl_acap_query=>select_rows( entity = entity names = VALUE #( ) where = where rows = 1 skip = 0
                                          order  = zcl_acap_query=>order_by( entity = entity orderby = VALUE #( ) ) ).
      ASSIGN rows->* TO <rows>.
      IF <rows> IS NOT INITIAL.
        result = REF #( <rows>[ 1 ] ).
      ENDIF.
      RETURN.
    ENDIF.
    " a row that where leaves out does not exist
    IF entity-view-condition IS NOT INITIAL.
      IF zcl_acap_query=>count_rows( entity = entity extra = where ) = 0.
        RETURN.
      ENDIF.
    ENDIF.
    CREATE DATA rows TYPE STANDARD TABLE OF (entity-source).
    ASSIGN rows->* TO <rows>.
    SELECT (what) FROM (entity-source) WHERE (where) INTO CORRESPONDING FIELDS OF TABLE @<rows> UP TO 1 ROWS.
    IF <rows> IS NOT INITIAL.
      result = new_row( entity ).
      ASSIGN result->* TO FIELD-SYMBOL(<row>).
      <row> = <rows>[ 1 ].
    ENDIF.
  ENDMETHOD.


  METHOD fetch_own.
    IF entity-restrictions IS INITIAL.
      RETURN.
    ENDIF.
    TRY.
        DATA(filter) = access->restrict( entity = entity service = service event = event activity = activity ).
      CATCH zcx_axp_http_error.
        " no grant at all: check_row says so, if the row exists
        RETURN.
    ENDTRY.
    " the row of the table is needed, but the condition speaks of fields of other entities: two statements
    IF entity-view IS NOT INITIAL OR zcl_acap_source=>needs_with( filter-where ) = abap_true.
      RETURN.
    ENDIF.
    " host variables of the date, time and decimal values of the condition
    zcl_acap_filter=>host_values( EXPORTING filter = filter
                                  IMPORTING u1 = DATA(u1) u2 = DATA(u2) u3 = DATA(u3) u4 = DATA(u4)
                                            d1 = DATA(d1) d2 = DATA(d2) d3 = DATA(d3) d4 = DATA(d4) ).
    DATA(from_source) = to_upper( entity-source ) && COND string( WHEN filter-aliased = abap_true THEN ` AS p` ).
    DATA(where) = zcl_acap_query=>where_key( entity = entity keys = keys ).
    IF filter-where IS NOT INITIAL.
      where = |{ where } AND ( { filter-where } )|.
    ENDIF.
    DATA(what) = columns( entity = entity streams = streams ).
    DATA rows TYPE REF TO data.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    CREATE DATA rows TYPE STANDARD TABLE OF (entity-source).
    ASSIGN rows->* TO <rows>.
    TRY.
        SELECT (what) FROM (from_source) WHERE (where) INTO CORRESPONDING FIELDS OF TABLE @<rows> UP TO 1 ROWS.
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_error.
        RETURN.
    ENDTRY.
    IF <rows> IS NOT INITIAL.
      result = new_row( entity ).
      ASSIGN result->* TO FIELD-SYMBOL(<row>).
      <row> = <rows>[ 1 ].
    ENDIF.
  ENDMETHOD.


  METHOD run.
    IF has_handlers( entity = entity event = event ) = abap_false.
      RETURN.
    ENDIF.
    DATA(shown) = event.
    DATA(data) = row.
    DATA(before) = old.
    IF entity-draft-source IS NOT INITIAL.
      " a handler for drafts gets rows of the table entity, as the one for active entities does
      shown = SWITCH #( event WHEN zif_acap_handler=>event-create THEN zif_acap_handler=>event-new
                              WHEN zif_acap_handler=>event-update THEN zif_acap_handler=>event-patch
                              WHEN zif_acap_handler=>event-delete THEN zif_acap_handler=>event-discard
                              ELSE event ).
      CREATE DATA data TYPE (entity-draft-source).
      MOVE-CORRESPONDING row->* TO data->*.
      IF old IS BOUND.
        CREATE DATA before TYPE (entity-draft-source).
        MOVE-CORRESPONDING old->* TO before->*.
      ENDIF.
    ENDIF.
    culprit = entity-name && zcl_acap_query=>key_text( entity = entity keys = keys_of( entity = entity row = row ) ).
    DATA(context) = NEW zcl_acap_context( event = shown entity = entity request = request data = data old = before
                                          messages = messages ).
    LOOP AT handlers INTO DATA(registration).
      IF registration-phase <> phase OR to_lower( registration-entity ) <> to_lower( entity-name ).
        CONTINUE.
      ENDIF.
      IF registration-event IS NOT INITIAL AND registration-event <> event.
        CONTINUE.
      ENDIF.
      zcl_acap_client=>touched( ).
      registration-handler->handle( context ).
      IF entity-draft-source IS NOT INITIAL.
        MOVE-CORRESPONDING data->* TO row->*.
      ENDIF.
      " a handler that added error messages refuses the request: all of them in one answer
      IF messages->has_error( ).
        RAISE EXCEPTION messages->error( ).
      ENDIF.
    ENDLOOP.
    CLEAR culprit.
    result = context->handled.
  ENDMETHOD.


  METHOD check_match.
    DATA(tag) = ``.
    IF entity-etag IS NOT INITIAL.
      IF conditions-if_match IS INITIAL.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 428
                                               code    = `PRECONDITION_REQUIRED`
                                               message = `Send If-Match with the ETag of the entity` ).
      ENDIF.
      tag = zcl_acap_json=>etag( fields = entity-fields etag_field = entity-etag data = row->* ).
    ENDIF.
    zcl_acap_condition=>check( conditions = conditions exists = abap_true tag = tag
                               changed    = zcl_acap_condition=>changed_of( field = entity-changed_at row = row->* ) ).
  ENDMETHOD.


  METHOD guard_field.
    result = COND #( WHEN entity-etag IS NOT INITIAL THEN entity-etag
                     WHEN conditions-if_unmodified_since IS NOT INITIAL AND conditions-if_match IS INITIAL
                     THEN entity-changed_at ).
  ENDMETHOD.


  METHOD bump_etag.
    IF entity-etag IS INITIAL.
      RETURN.
    ENDIF.
    ASSIGN COMPONENT entity-etag OF STRUCTURE row->* TO FIELD-SYMBOL(<tag>).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    DATA(field) = entity-fields[ name = entity-etag ].
    CASE field-edm.
      WHEN `Edm.DateTimeOffset`.
        <tag> = utclong_current( ).
      WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
        <tag> = <tag> + 1.
    ENDCASE.
  ENDMETHOD.


  METHOD link_where.
    " compositions only: an association owns nothing, so it is never written through
    result = zcl_acap_query=>link_where( parent = parent composition = composition row = row ).
  ENDMETHOD.


  METHOD insert_entity.
    IF depth > 4.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The body nests deeper than 4 levels` ).
    ENDIF.
    access->check( entity = entity activity = zcl_acap_access=>activity-create ).
    access->condition( entity = entity event = `CREATE` activity = zcl_acap_access=>activity-create ).
    DATA(row) = new_row( entity ).
    ASSIGN row->* TO FIELD-SYMBOL(<row>).
    DATA provided TYPE string_table.
    LOOP AT take_paths( entity = entity body = body ) INTO DATA(part).
      IF has_values( part-node ) = abap_true.
        body->set( name = part-composition value = part-node ).
      ENDIF.
    ENDLOOP.
    DATA(binds) = take_binds( entity = entity body = body ).
    zcl_acap_body=>fill( EXPORTING entity = entity node = body CHANGING row = <row> provided = provided ).
    put_binds( EXPORTING entity = entity binds = binds row = row CHANGING provided = provided ).

    " the link to the parent comes from the parent, whatever the body says
    IF parent_row IS BOUND.
      LOOP AT composition-links INTO DATA(link).
        ASSIGN COMPONENT link-parent_field OF STRUCTURE parent_row->* TO FIELD-SYMBOL(<from>).
        ASSIGN COMPONENT link-child_field OF STRUCTURE <row> TO FIELD-SYMBOL(<to>).
        <to> = <from>.
        APPEND link-child_field TO provided.
      ENDLOOP.
    ENDIF.

    " a key that is a GUID and not sent is made here
    LOOP AT entity-keys INTO DATA(key_name).
      IF line_exists( provided[ table_line = key_name ] ).
        CONTINUE.
      ENDIF.
      IF entity-fields[ name = key_name ]-edm = `Edm.Guid`.
        ASSIGN COMPONENT key_name OF STRUCTURE <row> TO FIELD-SYMBOL(<guid>).
        TRY.
            <guid> = cl_system_uuid=>create_uuid_x16_static( ).
          CATCH cx_uuid_error INTO DATA(uuid_error).
            RAISE EXCEPTION zcx_axp_http_error=>internal( message = uuid_error->get_text( ) ).
        ENDTRY.
        APPEND key_name TO provided.
      ENDIF.
    ENDLOOP.

    " before the handlers, so that they see the key. A number sent by the client is refused, not ignored: it
    " would expect that key. null and "" count as not sent
    IF entity-number_field IS NOT INITIAL.
      DATA(number_prop) = entity-fields[ name = entity-number_field ]-prop.
      IF body->has( number_prop ).
        DATA(sent) = body->get( number_prop ).
        IF sent->get_kind( ) <> zif_axp_json_node=>kind-null
            AND NOT ( sent->get_kind( ) = zif_axp_json_node=>kind-string AND sent->as_string( ) = `` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |{ number_prop } is assigned by the number range; do not send it| target = number_prop ).
        ENDIF.
      ENDIF.
      IF entity-number_late = abap_false.
        number_key( entity = entity row = row ).
        APPEND entity-number_field TO provided.
      ELSEIF entity-draft-source IS NOT INITIAL.
        ASSIGN COMPONENT entity-number_field OF STRUCTURE <row> TO FIELD-SYMBOL(<temporary>).
        <temporary> = temporary_key( ).
        APPEND entity-number_field TO provided.
      ENDIF.
    ENDIF.
    DATA(drawn_late) = xsdbool( entity-number_field IS NOT INITIAL AND entity-number_late = abap_true AND entity-draft-source IS INITIAL ).

    " a child of a replaced list that was there before: what the client cannot see stays
    IF replaced IS NOT INITIAL.
      DATA(before) = VALUE #( replaced[ name = entity-name
        && zcl_acap_query=>key_text( entity = entity keys = keys_of( entity = entity row = row ) ) ]-row OPTIONAL ).
      IF before IS BOUND.
        copy_hidden( entity = entity from = before to = row ).
      ENDIF.
    ENDIF.

    stamp( entity = entity row = row created = abap_true ).
    bump_etag( entity = entity row = row ).
    IF entity-etag IS NOT INITIAL AND NOT line_exists( provided[ table_line = entity-etag ] ).
      ASSIGN COMPONENT entity-etag OF STRUCTURE <row> TO FIELD-SYMBOL(<tag>).
      IF sy-subrc = 0 AND <tag> IS INITIAL AND entity-fields[ name = entity-etag ]-edm CP `Edm.Int*`.
        <tag> = 1.
      ENDIF.
    ENDIF.

    " a key that is not known yet cannot be locked, and nobody else has it
    IF drawn_late = abap_false AND needs_lock( entity = entity event = zif_acap_handler=>event-create ) = abap_true.
      lock( entity = entity row = row ).
    ENDIF.
    run( phase = zif_acap_handler=>phase-before event = zif_acap_handler=>event-create entity = entity row = row ).
    check_required( entity = entity row = row ).
    check_streams( entity = entity row = row ).
    check_targets( entity = entity row = row ).
    check_uniques( entity = entity row = row ).
    " only now, so that a refused create takes no number
    IF drawn_late = abap_true.
      number_key( entity = entity row = row ).
    ENDIF.

    LOOP AT entity-keys INTO key_name.
      ASSIGN COMPONENT key_name OF STRUCTURE <row> TO FIELD-SYMBOL(<key>).
      IF <key> IS INITIAL AND NOT line_exists( provided[ table_line = key_name ] ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ entity-fields[ name = key_name ]-prop } is a key and must be sent| ).
      ENDIF.
    ENDLOOP.

    IF run( phase = zif_acap_handler=>phase-on event = zif_acap_handler=>event-create entity = entity row = row ) = abap_false.
      INSERT (entity-source) FROM @<row>.
      IF sy-subrc <> 0.
        IF entity-draft-source IS NOT INITIAL.
          RAISE EXCEPTION NEW zcx_axp_http_error( status = 409 code = `DRAFT_ALREADY_EXISTS`
                                                 message = `A draft for this entity already exists` ).
        ENDIF.
        RAISE EXCEPTION conflict( |{ entity-name }{ zcl_acap_query=>key_text( entity = entity keys = keys_of( entity = entity row = row ) ) } already exists| ).
      ENDIF.
      zcl_acap_client=>touched( ).
    ENDIF.
    note_written( entity = entity keys = keys_of( entity = entity row = row ) ).
    " the new row has to be one the user may create: a 403 rolls the request back
    IF entity-restrictions IS NOT INITIAL.
      access->check_row( entity = entity service = service event = `CREATE` activity = zcl_acap_access=>activity-create
                         where  = zcl_acap_query=>where_key( entity = entity keys = keys_of( entity = entity row = row ) ) ).
    ENDIF.

    insert_children( entity = entity body = body row = row depth = depth ).
    run( phase = zif_acap_handler=>phase-after event = zif_acap_handler=>event-create entity = entity row = row ).
    result = row.
  ENDMETHOD.


  METHOD insert_children.
    LOOP AT entity-compositions INTO DATA(composition).
      IF NOT body->has( composition-name ).
        CONTINUE.
      ENDIF.
      DATA(list) = body->get( composition-name ).
      IF composition-many = abap_false.
        IF only_many = abap_true OR list->get_kind( ) = zif_axp_json_node=>kind-null.
          CONTINUE.
        ENDIF.
        IF list->get_kind( ) <> zif_axp_json_node=>kind-object.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ composition-name } must be an object or null|
                                                          target  = composition-name ).
        ENDIF.
        count_items( 1 ).
        insert_entity( entity = entity_of( composition-target ) body = list composition = composition parent = entity
                       parent_row = row depth = depth + 1 ).
        CONTINUE.
      ENDIF.
      IF list->get_kind( ) <> zif_axp_json_node=>kind-array.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ composition-name } must be an array| ).
      ENDIF.
      DATA(child) = entity_of( composition-target ).
      DATA(count) = list->size( ).
      count_items( count ).
      DATA(index) = 1.
      WHILE index <= count.
        DATA(item) = list->at( index ).
        IF item->get_kind( ) <> zif_axp_json_node=>kind-object.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Every item of { composition-name } must be an object| ).
        ENDIF.
        insert_entity( entity = child body = item composition = composition parent = entity parent_row = row depth = depth + 1 ).
        index = index + 1.
      ENDWHILE.
    ENDLOOP.
  ENDMETHOD.


  METHOD copy_hidden.
    LOOP AT entity-hidden INTO DATA(column).
      ASSIGN COMPONENT column-name OF STRUCTURE from->* TO FIELD-SYMBOL(<stored>).
      ASSIGN COMPONENT column-name OF STRUCTURE to->* TO FIELD-SYMBOL(<target>).
      <target> = <stored>.
    ENDLOOP.
  ENDMETHOD.


  METHOD remember_children.
    DATA(child) = entity_of( composition-target ).
    IF child-hidden IS INITIAL AND child-compositions IS INITIAL.
      RETURN.
    ENDIF.
    DATA(where) = link_where( parent = entity composition = composition row = row ).
    DATA(what) = columns( entity = child streams = abap_false ).
    DATA rows TYPE REF TO data.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    CREATE DATA rows TYPE STANDARD TABLE OF (child-source).
    ASSIGN rows->* TO <rows>.
    SELECT (what) FROM (child-source) WHERE (where) INTO CORRESPONDING FIELDS OF TABLE @<rows>.
    LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<child>).
      DATA(stored) = REF data( <child> ).
      IF child-hidden IS NOT INITIAL.
        INSERT VALUE #( name = child-name && zcl_acap_query=>key_text( entity = child keys = keys_of( entity = child row = stored ) )
                        row  = stored ) INTO TABLE replaced.
      ENDIF.
      LOOP AT child-compositions INTO DATA(below).
        remember_children( entity = child composition = below row = stored ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD replace_children.
    " only a composition that leads to hidden columns costs a read
    DATA(any_hidden) = abap_false.
    LOOP AT service-entities TRANSPORTING NO FIELDS WHERE hidden IS NOT INITIAL.
      any_hidden = abap_true.
      EXIT.
    ENDLOOP.
    CLEAR replaced.
    LOOP AT entity-compositions INTO DATA(composition) WHERE many = abap_true.
      IF body->has( composition-name ).
        IF any_hidden = abap_true.
          remember_children( entity = entity composition = composition row = row ).
        ENDIF.
        delete_children( entity = entity composition = composition row = row ).
      ENDIF.
    ENDLOOP.
    insert_children( entity = entity body = body row = row depth = 0 only_many = abap_true ).
    CLEAR replaced.
    LOOP AT entity-compositions INTO composition WHERE many = abap_false.
      IF body->has( composition-name ).
        write_one( entity = entity composition = composition row = row node = body->get( composition-name ) replace = replace ).
      ENDIF.
      READ TABLE parts INTO DATA(part) WITH KEY composition = composition-name.
      IF sy-subrc = 0.
        " a PUT names the fields of this entity: the others of the child keep their values
        write_one( entity = entity composition = composition row = row node = part-node replace = abap_false paths = abap_true ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD delete_children.
    DATA(child) = entity_of( composition-target ).
    DATA(where) = link_where( parent = entity composition = composition row = row ).
    " without delete handlers the children go with one statement, and their streams are not read
    DATA(handled) = has_handlers( entity = child event = zif_acap_handler=>event-delete ).
    IF handled = abap_false AND child-compositions IS INITIAL.
      DATA found TYPE i.
      SELECT COUNT( * ) FROM (child-source) WHERE (where) INTO @found.
      IF found > 0.
        access->check( entity = child activity = zcl_acap_access=>activity-delete ).
        DELETE FROM (child-source) WHERE (where).
        zcl_acap_client=>touched( ).
      ENDIF.
      RETURN.
    ENDIF.
    DATA(what) = columns( entity = child streams = handled ).
    DATA rows TYPE REF TO data.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    CREATE DATA rows TYPE STANDARD TABLE OF (child-source).
    ASSIGN rows->* TO <rows>.
    SELECT (what) FROM (child-source) WHERE (where) INTO CORRESPONDING FIELDS OF TABLE @<rows>.
    IF handled = abap_true.
      LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<child>).
        remove_row( entity = child row = REF #( <child> ) ).
      ENDLOOP.
    ELSEIF <rows> IS NOT INITIAL.
      access->check( entity = child activity = zcl_acap_access=>activity-delete ).
      " the rows first, then what is below them: data that points back at itself ends this way
      DELETE FROM (child-source) WHERE (where).
      zcl_acap_client=>touched( ).
      LOOP AT <rows> ASSIGNING <child>.
        LOOP AT child-compositions INTO DATA(below).
          delete_children( entity = child composition = below row = REF #( <child> ) ).
        ENDLOOP.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD remove_row.
    access->check( entity = entity activity = zcl_acap_access=>activity-delete ).
    " a child that goes with its parent follows the restrict annotation of the parent, checked before this
    run( phase = zif_acap_handler=>phase-before event = zif_acap_handler=>event-delete entity = entity row = row old = row ).
    DATA(where) = zcl_acap_query=>where_key( entity = entity keys = keys_of( entity = entity row = row ) ).
    DELETE FROM (entity-source) WHERE (where).
    zcl_acap_client=>touched( ).
    LOOP AT entity-compositions INTO DATA(composition).
      delete_children( entity = entity composition = composition row = row ).
    ENDLOOP.
    run( phase = zif_acap_handler=>phase-after event = zif_acap_handler=>event-delete entity = entity row = row old = row ).
  ENDMETHOD.


  METHOD create.
    IF entity-insertable = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>method_not_allowed( message = |{ entity-name } cannot be created| ).
    ENDIF.
    result-row = insert_entity( entity = entity body = body composition = composition parent = parent parent_row = parent_row ).
    IF origin IS INITIAL.
      origin = entity-name && zcl_acap_query=>key_text( entity = entity keys = keys_of( entity = entity row = result-row ) ).
    ENDIF.
    result-status = 201.
    result-keys = keys_of( entity = entity row = result-row ).
    IF origin IS INITIAL.
      origin = entity-name && zcl_acap_query=>key_text( entity = entity keys = result-keys ).
    ENDIF.
    IF entity-etag IS NOT INITIAL.
      result-etag = zcl_acap_json=>etag( fields = entity-fields etag_field = entity-etag data = result-row->* ).
    ENDIF.
  ENDMETHOD.


  METHOD check_child.
    DATA(row) = COND #( WHEN current IS BOUND THEN current ELSE fetch( entity = child keys = child_keys streams = abap_false ) ).
    IF row IS NOT BOUND.
      RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No { child-name } with this key| ).
    ENDIF.
    LOOP AT composition-links INTO DATA(link).
      ASSIGN COMPONENT link-parent_field OF STRUCTURE parent_row->* TO FIELD-SYMBOL(<own>).
      ASSIGN COMPONENT link-child_field OF STRUCTURE row->* TO FIELD-SYMBOL(<theirs>).
      IF <own> <> <theirs>.
        RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |{ child-name } does not belong to { parent-name }| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD update.
    IF entity-updatable = abap_false AND entity-upsert = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>method_not_allowed( message = |{ entity-name } cannot be changed| ).
    ENDIF.
    " a restricted row of the user is read and checked by one statement; only otherwise is it looked up again
    IF origin IS INITIAL.
      origin = entity-name && zcl_acap_query=>key_text( entity = entity keys = keys ).
    ENDIF.
    DATA(streams) = needs_streams( entity = entity body = body replace = replace ).
    DATA(stale) = abap_false.
    IF needs_lock( entity = entity event = zif_acap_handler=>event-update streams = streams ) = abap_true.
      lock( EXPORTING entity = entity keys = keys IMPORTING fresh = stale ).
    ENDIF.
    DATA(old) = fetch_own( entity = entity keys = keys event = `UPDATE` activity = zcl_acap_access=>activity-change
                           streams = streams ).
    DATA(own) = xsdbool( old IS BOUND ).
    IF own = abap_false.
      " a row the caller has read lacks the streams, and was read before the lock
      old = COND #( WHEN current IS BOUND AND stale = abap_false AND ( streams = abap_false OR entity-streams IS INITIAL )
                    THEN current
                    ELSE fetch( entity = entity keys = keys streams = streams ) ).
    ENDIF.
    IF old IS NOT BOUND.
      IF entity-upsert = abap_false OR entity-insertable = abap_false.
        RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No { entity-name } with this key| ).
      ENDIF.
      " If-Match says the client meant an existing entity: nothing is created
      zcl_acap_condition=>check( conditions = conditions exists = abap_false ).
      " upsert: the keys of the URL are the keys of the new entity
      LOOP AT keys INTO DATA(url_key).
        DATA(url_field) = entity-fields[ name = url_key-field ].
        body->set( name  = url_field-prop
                   value = SWITCH #( url_field-edm
                             WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64` OR `Edm.Decimal` OR `Edm.Double`
                             THEN zcl_axp_json_tree=>number( CONV decfloat34( url_key-literal ) )
                             WHEN `Edm.Boolean`
                             THEN zcl_axp_json_tree=>boolean( xsdbool( url_key-literal = `true` ) )
                             ELSE zcl_axp_json_tree=>text( url_key-literal ) ) ).
      ENDLOOP.
      result-row = insert_entity( entity = entity body = body ).
      result-status = 201.
      result-keys = keys_of( entity = entity row = result-row ).
      IF entity-etag IS NOT INITIAL.
        result-etag = zcl_acap_json=>etag( fields = entity-fields etag_field = entity-etag data = result-row->* ).
      ENDIF.
      RETURN.
    ENDIF.
    IF entity-updatable = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>method_not_allowed( message = |{ entity-name } cannot be changed| ).
    ENDIF.
    access->check( entity = entity activity = zcl_acap_access=>activity-change ).
    IF entity-restrictions IS NOT INITIAL AND own = abap_false.
      access->check_row( entity = entity service = service event = `UPDATE` activity = zcl_acap_access=>activity-change
                         where  = zcl_acap_query=>where_key( entity = entity keys = keys ) ).
    ENDIF.
    check_match( entity = entity row = old conditions = conditions ).

    DATA(new) = new_row( entity ).
    ASSIGN new->* TO FIELD-SYMBOL(<new>).
    ASSIGN old->* TO FIELD-SYMBOL(<old>).
    IF replace = abap_true.
      LOOP AT entity-fields INTO DATA(field) WHERE is_key = abap_true OR read_only = abap_true.
        ASSIGN COMPONENT field-name OF STRUCTURE <old> TO FIELD-SYMBOL(<kept>).
        ASSIGN COMPONENT field-name OF STRUCTURE <new> TO FIELD-SYMBOL(<target>).
        IF <kept> IS ASSIGNED AND <target> IS ASSIGNED.
          <target> = <kept>.
        ENDIF.
      ENDLOOP.
      " the client does not know the hidden columns, so leaving them out does not mean clearing them
      copy_hidden( entity = entity from = old to = new ).
    ELSE.
      <new> = <old>.
    ENDIF.
    " a PUT of the entity does not touch its streams: they are not part of its representation. The media type
    " goes with the content: it is kept too, unless the body names another
    LOOP AT entity-streams INTO DATA(stream).
      ASSIGN COMPONENT stream-name OF STRUCTURE <old> TO FIELD-SYMBOL(<stored>).
      ASSIGN COMPONENT stream-name OF STRUCTURE <new> TO FIELD-SYMBOL(<content>).
      <content> = <stored>.
      " a draft may leave the content to the active entity
      IF <content> IS NOT INITIAL OR entity-draft-source IS NOT INITIAL.
        ASSIGN COMPONENT stream-media_type OF STRUCTURE <old> TO FIELD-SYMBOL(<stored_type>).
        ASSIGN COMPONENT stream-media_type OF STRUCTURE <new> TO FIELD-SYMBOL(<type>).
        <type> = <stored_type>.
      ENDIF.
    ENDLOOP.
    DATA provided TYPE string_table.
    " Items@delta: taken out of the body, applied after the entity itself
    TYPES:
      BEGIN OF ty_delta,
        composition TYPE zif_acap_model=>ty_composition,
        items       TYPE REF TO zif_axp_json_node,
      END OF ty_delta.
    DATA deltas TYPE STANDARD TABLE OF ty_delta WITH EMPTY KEY.
    LOOP AT entity-compositions INTO DATA(owned) WHERE many = abap_true.
      DATA(delta_name) = COND string( WHEN body->has( owned-name && `@delta` ) THEN owned-name && `@delta`
                                      WHEN body->has( owned-name && `@odata.delta` ) THEN owned-name && `@odata.delta` ).
      IF delta_name IS INITIAL.
        CONTINUE.
      ENDIF.
      IF replace = abap_true OR body->has( owned-name ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ delta_name } belongs to PATCH and cannot be sent with { owned-name }| ).
      ENDIF.
      APPEND VALUE #( composition = owned items = body->get( delta_name ) ) TO deltas.
      body->remove( delta_name ).
    ENDLOOP.
    DATA(parts) = take_paths( entity = entity body = body ).
    DATA(binds) = take_binds( entity = entity body = body ).
    zcl_acap_body=>fill( EXPORTING entity = entity node = body CHANGING row = <new> provided = provided ).
    put_binds( EXPORTING entity = entity binds = binds row = new CHANGING provided = provided ).

    LOOP AT entity-keys INTO DATA(key_name).
      ASSIGN COMPONENT key_name OF STRUCTURE <old> TO FIELD-SYMBOL(<old_key>).
      ASSIGN COMPONENT key_name OF STRUCTURE <new> TO FIELD-SYMBOL(<new_key>).
      IF <old_key> <> <new_key>.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ entity-fields[ name = key_name ]-prop } is a key and cannot be changed| ).
      ENDIF.
    ENDLOOP.

    " a field that cannot change after create: sent with another value is a 400, left out of a PUT it keeps its value
    LOOP AT entity-immutable INTO DATA(immutable_name).
      ASSIGN COMPONENT immutable_name OF STRUCTURE <old> TO FIELD-SYMBOL(<immutable_old>).
      ASSIGN COMPONENT immutable_name OF STRUCTURE <new> TO FIELD-SYMBOL(<immutable_new>).
      IF <immutable_old> = <immutable_new>.
        CONTINUE.
      ENDIF.
      IF replace = abap_true AND NOT line_exists( provided[ table_line = immutable_name ] ).
        <immutable_new> = <immutable_old>.
      ELSE.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request(
          message = |{ entity-fields[ name = immutable_name ]-prop } cannot be changed after the entity was created|
          target  = entity-fields[ name = immutable_name ]-prop ).
      ENDIF.
    ENDLOOP.
    stamp( entity = entity row = new created = abap_false ).
    bump_etag( entity = entity row = new ).
    run( phase = zif_acap_handler=>phase-before event = zif_acap_handler=>event-update entity = entity row = new old = old ).
    check_required( entity = entity row = new ).
    check_streams( entity = entity row = new old = old ).
    check_targets( entity = entity row = new old = old ).
    check_uniques( entity = entity row = new old = old ).

    IF run( phase = zif_acap_handler=>phase-on event = zif_acap_handler=>event-update entity = entity row = new old = old ) = abap_false.
      DATA(where) = zcl_acap_query=>where_key( entity = entity keys = keys ).
      DATA(guarded) = guard_field( entity = entity conditions = conditions ).
      IF guarded IS NOT INITIAL.
        " the statement writes only if the ETag is still the one that was checked; a concurrent change
        " gives dbcnt 0
        ASSIGN COMPONENT guarded OF STRUCTURE <old> TO FIELD-SYMBOL(<etag_old>).
        where = |{ where } AND { guarded } = @<etag_old>|.
      ENDIF.
      DATA(assignments) = set_clause( entity = entity old = old new = new replace = replace always = guarded ).
      IF assignments IS NOT INITIAL.
        DATA(changed) = concat_lines_of( table = assignments sep = `, ` ).
        UPDATE (entity-source) SET (changed) WHERE (where).
        zcl_acap_client=>touched( ).
        IF sy-dbcnt = 0 AND guarded IS NOT INITIAL.
          RAISE EXCEPTION NEW zcx_axp_http_error( status  = 412
                                                 code    = `PRECONDITION_FAILED`
                                                 message = `The entity changed since you read it; read it again` ).
        ELSEIF sy-dbcnt = 0.
          RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No { entity-name } with this key| ).
        ENDIF.
      ENDIF.
    ENDIF.

    note_written( entity = entity keys = keys_of( entity = entity row = new ) ).
    replace_children( entity = entity body = body row = new replace = replace parts = parts ).
    IF deltas IS NOT INITIAL.
      DATA(changes) = NEW zcl_acap_delta( service = service writer = me ).
      LOOP AT deltas INTO DATA(delta).
        changes->apply( entity      = entity_of( delta-composition-target )
                        items       = delta-items
                        composition = delta-composition
                        parent      = entity
                        parent_row  = new
                        nested      = abap_true ).
      ENDLOOP.
    ENDIF.
    run( phase = zif_acap_handler=>phase-after event = zif_acap_handler=>event-update entity = entity row = new old = old ).

    result-status = 200.
    result-row = new.
    result-keys = keys.
    IF entity-etag IS NOT INITIAL.
      result-etag = zcl_acap_json=>etag( fields = entity-fields etag_field = entity-etag data = <new> ).
    ENDIF.
  ENDMETHOD.


  METHOD delete.
    IF entity-deletable = abap_false.
      RAISE EXCEPTION zcx_axp_http_error=>method_not_allowed( message = |{ entity-name } cannot be deleted| ).
    ENDIF.
    access->check( entity = entity activity = zcl_acap_access=>activity-delete ).
    DATA(stale) = abap_false.
    IF needs_lock( entity = entity event = zif_acap_handler=>event-delete ) = abap_true.
      lock( EXPORTING entity = entity keys = keys IMPORTING fresh = stale ).
    ENDIF.
    " a restricted row of the user is read and checked by one statement; only otherwise is it looked up again
    DATA(streams) = has_handlers( entity = entity event = zif_acap_handler=>event-delete ).
    DATA(old) = fetch_own( entity = entity keys = keys event = `DELETE` activity = zcl_acap_access=>activity-delete
                           streams = streams ).
    DATA(own) = xsdbool( old IS BOUND ).
    IF own = abap_false.
      old = COND #( WHEN current IS BOUND AND stale = abap_false AND ( streams = abap_false OR entity-streams IS INITIAL ) THEN current
                    ELSE fetch( entity = entity keys = keys streams = streams ) ).
    ENDIF.
    IF old IS NOT BOUND.
      RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No { entity-name } with this key| ).
    ENDIF.
    IF entity-restrictions IS NOT INITIAL AND own = abap_false.
      access->check_row( entity = entity service = service event = `DELETE` activity = zcl_acap_access=>activity-delete
                         where  = zcl_acap_query=>where_key( entity = entity keys = keys ) ).
    ENDIF.
    check_match( entity = entity row = old conditions = conditions ).
    run( phase = zif_acap_handler=>phase-before event = zif_acap_handler=>event-delete entity = entity row = old old = old ).

    IF run( phase = zif_acap_handler=>phase-on event = zif_acap_handler=>event-delete entity = entity row = old old = old ) = abap_false.
      ASSIGN old->* TO FIELD-SYMBOL(<old>).
      DATA(where) = zcl_acap_query=>where_key( entity = entity keys = keys ).
      DATA(guarded) = guard_field( entity = entity conditions = conditions ).
      IF guarded IS NOT INITIAL.
        ASSIGN COMPONENT guarded OF STRUCTURE <old> TO FIELD-SYMBOL(<etag_old>).
        where = where && | AND { guarded } = @<etag_old>|.
      ENDIF.
      DELETE FROM (entity-source) WHERE (where).
      IF sy-dbcnt = 0.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 412
                                               code    = `PRECONDITION_FAILED`
                                               message = `The entity changed since you read it; read it again` ).
      ENDIF.
      zcl_acap_client=>touched( ).
      LOOP AT entity-compositions INTO DATA(composition).
        delete_children( entity = entity composition = composition row = old ).
      ENDLOOP.
    ENDIF.
    run( phase = zif_acap_handler=>phase-after event = zif_acap_handler=>event-delete entity = entity row = old old = old ).
  ENDMETHOD.

ENDCLASS.
