"! Delta payloads of PATCH (OData 4.01): a delta of a collection, or Nav@delta inside one entity. Every
"! item is written with the ordinary create, update and delete, so flags, checks and handlers apply to it.
"! All or nothing: one refused item refuses the request.
CLASS zcl_acap_delta DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING service TYPE zif_acap_model=>ty_service
                writer  TYPE REF TO zcl_acap_write.

    "! A body whose context ends with $delta and that lists its changes in value
    CLASS-METHODS is_delta
      IMPORTING body          TYPE REF TO zif_axp_json_node
      RETURNING VALUE(result) TYPE abap_bool
      RAISING   zcx_axp_http_error.

    "! The keys named by an entity reference such as Projects('P1'), relative or a full URL; 400 otherwise
    CLASS-METHODS url_keys
      IMPORTING url           TYPE string
                entity        TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_keys
      RAISING   zcx_axp_http_error.

    "! nested: the items are inside the PATCH of their parent, whose If-Match covers them
    METHODS apply
      IMPORTING entity      TYPE zif_acap_model=>ty_entity
                items       TYPE REF TO zif_axp_json_node
                composition TYPE zif_acap_model=>ty_composition OPTIONAL
                parent      TYPE zif_acap_model=>ty_entity OPTIONAL
                parent_row  TYPE REF TO data OPTIONAL
                nested      TYPE abap_bool DEFAULT abap_false
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    DATA service TYPE zif_acap_model=>ty_service.
    DATA writer TYPE REF TO zcl_acap_write.

    "! The text of the first of the two members that the node has
    CLASS-METHODS member
      IMPORTING node          TYPE REF TO zif_axp_json_node
                name          TYPE string
                other         TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_delta IMPLEMENTATION.

  METHOD constructor.
    me->service = service.
    me->writer = writer.
  ENDMETHOD.


  METHOD member.
    DATA(wanted) = COND string( WHEN node->has( name ) THEN name
                                WHEN other IS NOT INITIAL AND node->has( other ) THEN other ).
    IF wanted IS INITIAL.
      RETURN.
    ENDIF.
    DATA(value) = node->get( wanted ).
    IF value->get_kind( ) = zif_axp_json_node=>kind-string.
      result = value->as_string( ).
    ENDIF.
  ENDMETHOD.


  METHOD is_delta.
    DATA(context) = member( node = body name = `@context` other = `@odata.context` ).
    result = xsdbool( context CP `*$delta` AND body->has( `value` ) ).
  ENDMETHOD.


  METHOD url_keys.
    " only the last segment counts, so a full URL of the service works too
    DATA(segment) = match( val = url pcre = `(^|/)` && entity-name && `\([^/]*\)$` ).
    IF segment IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ url } is not a reference to one of { entity-name }| ).
    ENDIF.
    segment = replace( val = segment pcre = `^/` with = `` ).
    DATA(resource) = zcl_acap_url=>parse_path( path = segment service = service ).
    result = resource-keys.
  ENDMETHOD.


  METHOD apply.
    IF items->get_kind( ) <> zif_axp_json_node=>kind-array.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `The changes of a delta must be an array` ).
    ENDIF.
    DATA(count) = items->size( ).
    writer->count_items( count ).
    DATA(index) = 1.
    WHILE index <= count.
      DATA(item) = items->at( index ).
      index = index + 1.
      IF item->get_kind( ) <> zif_axp_json_node=>kind-object.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `Every change of a delta must be an object` ).
      ENDIF.
      DATA(context) = member( node = item name = `@context` other = `@odata.context` ).
      IF context CP `*$link` OR context CP `*$deletedLink`.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                                code    = `NOT_IMPLEMENTED`
                                                message = `Added and deleted links in a delta are not implemented` ).
      ENDIF.
      " 4.01: @removed; 4.0: a deleted entity with id and reason as plain members
      DATA(old_form) = xsdbool( context CP `*$deletedEntity` AND NOT item->has( `@removed` ) ).
      DATA(removed) = xsdbool( old_form = abap_true OR item->has( `@removed` ) OR item->has( `@odata.removed` ) ).
      DATA(url) = member( node = item name = `@id` other = `@odata.id` ).
      IF url IS INITIAL AND old_form = abap_true.
        url = member( node = item name = `id` ).
      ENDIF.

      DATA(keys) = VALUE zif_acap_url=>ty_keys( ).
      DATA(known) = abap_true.
      IF url IS NOT INITIAL.
        keys = url_keys( url = url entity = entity service = service ).
      ELSE.
        DATA row TYPE REF TO data.
        CREATE DATA row TYPE (entity-source).
        LOOP AT entity-keys INTO DATA(key_name).
          DATA(field) = entity-fields[ name = key_name ].
          ASSIGN COMPONENT key_name OF STRUCTURE row->* TO FIELD-SYMBOL(<key>).
          " a key that links to the parent is the parent's, not the item's
          DATA(link) = VALUE #( composition-links[ child_field = key_name ] OPTIONAL ).
          IF parent_row IS BOUND AND link IS NOT INITIAL.
            ASSIGN COMPONENT link-parent_field OF STRUCTURE parent_row->* TO FIELD-SYMBOL(<parent>).
            <key> = <parent>.
          ELSEIF item->has( field-prop ).
            zcl_acap_body=>convert( EXPORTING field = field node = item->get( field-prop ) CHANGING target = <key> ).
          ELSE.
            known = abap_false.
          ENDIF.
        ENDLOOP.
        IF known = abap_true.
          keys = writer->keys_of( entity = entity row = row ).
        ENDIF.
      ENDIF.

      DATA old TYPE REF TO data.
      CLEAR old.
      IF known = abap_true.
        " a lock that found no row says the item is new: nothing to read
        IF writer->lock_for_write( entity = entity keys = keys
             event = COND #( WHEN removed = abap_true THEN zif_acap_handler=>event-delete
                             ELSE zif_acap_handler=>event-update ) ) = abap_true.
          old = writer->fetch( entity = entity keys = keys streams = abap_false ).
        ENDIF.
      ENDIF.
      IF old IS BOUND AND parent_row IS BOUND.
        writer->check_child( parent = parent composition = composition parent_row = parent_row
                             child = entity child_keys = keys current = old ).
      ENDIF.
      DATA(etag) = member( node = item name = `@etag` other = `@odata.etag` ).
      DATA(conditions) = VALUE zcl_acap_condition=>ty_request(
        if_match = COND #( WHEN etag IS NOT INITIAL THEN etag WHEN nested = abap_true THEN `*` ) ).

      IF old IS NOT BOUND AND ( removed = abap_true OR url IS NOT INITIAL ).
        RAISE EXCEPTION zcx_axp_http_error=>not_found( message = |No { entity-name } with this key| ).
      ENDIF.
      IF removed = abap_true.
        writer->delete( entity = entity keys = keys conditions = conditions current = old ).
      ELSEIF old IS BOUND.
        writer->update( entity = entity keys = keys body = item replace = abap_false conditions = conditions current = old ).
      ELSE.
        writer->create( entity = entity body = item composition = composition parent = parent parent_row = parent_row ).
      ENDIF.
    ENDWHILE.
  ENDMETHOD.

ENDCLASS.
