"! How much control information an answer has: odata.metadata=minimal is what ACAP writes, none takes it out and full
"! adds types, ids and links. Both work on the finished answer, so that the usual one pays nothing
CLASS zcl_acap_control DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! Takes odata.metadata=none or full out of Accept and $format; empty for minimal
    CLASS-METHODS take_level
      CHANGING  call          TYPE zif_acap_exec=>ty_call
      RETURNING VALUE(result) TYPE string.

    CLASS-METHODS apply
      IMPORTING level   TYPE string
                service TYPE zif_acap_model=>ty_service
                call    TYPE zif_acap_exec=>ty_call
      CHANGING  reply   TYPE zif_acap_exec=>ty_reply
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    "! The object with its types, ids and links, and so everything expanded in it
    CLASS-METHODS full
      IMPORTING node          TYPE REF TO zif_axp_json_node
                entity        TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE REF TO zif_axp_json_node
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_control IMPLEMENTATION.

  METHOD take_level.
    DATA(pattern) = `(?i)(?:;|%3B)\s*(?:odata\.)?metadata(?:=|%3D)(none|full|minimal)`.
    " $format wins over Accept
    FIND PCRE `(?i)(?:^|&)(?:\$|%24)?format=[^&]*?(?:;|%3B)\s*(?:odata\.)?metadata(?:=|%3D)(none|full|minimal)` IN call-query
         SUBMATCHES result.
    IF sy-subrc = 0.
      call-query = replace( val = call-query pcre = pattern with = `` ).
    ENDIF.
    LOOP AT call-headers ASSIGNING FIELD-SYMBOL(<header>).
      IF to_lower( <header>-name ) = `accept`.
        IF result IS INITIAL.
          FIND PCRE pattern IN <header>-value SUBMATCHES result.
        ENDIF.
        <header>-value = replace( val = <header>-value pcre = pattern with = `` occ = 0 ).
      ENDIF.
    ENDLOOP.
    result = to_lower( result ).
    IF result = `minimal`.
      CLEAR result.
    ENDIF.
  ENDMETHOD.


  METHOD apply.
    READ TABLE reply-headers ASSIGNING FIELD-SYMBOL(<type>) WITH KEY name = `content-type`.
    IF sy-subrc <> 0 OR NOT <type>-value CP `application/json*`.
      RETURN.
    ENDIF.
    <type>-value = replace( val = <type>-value sub = `odata.metadata=minimal` with = |odata.metadata={ level }| ).
    IF reply-body IS INITIAL OR reply-status >= 300.
      RETURN.
    ENDIF.
    IF level = `none`.
      " the names with a quote behind them cannot be inside a text, where a quote has a backslash.
      " What stays: @odata.count and @odata.nextLink
      DATA(pattern) = `"[^"\\]*@odata\.(?:context|etag|type|id|editLink|mediaContentType|mediaReadLink|mediaEditLink)":"(?:[^"\\]|\\.)*"`.
      reply-body = replace( val = reply-body pcre = pattern && `,` with = `` occ = 0 ).
      reply-body = replace( val = reply-body pcre = `,?` && pattern with = `` occ = 0 ).
      RETURN.
    ENDIF.

    " what the answer is about says the path; results of $apply, properties and values have no entity
    DATA(path) = replace( val = call-path sub = `%24` with = `$` occ = 0 ).
    path = condense( val = path del = `/` ).
    IF call-query CS `$apply` OR call-query CS `%24apply` OR path CS `$` OR path = ``.
      RETURN.
    ENDIF.
    DATA(resource) = zcl_acap_url=>parse_path( path = path service = service ).
    DATA(name) = resource-entity.
    IF resource-operation IS NOT INITIAL.
      name = service-operations[ name = resource-operation entity = resource-entity ]-returns_entity.
    ELSEIF resource-property IS NOT INITIAL.
      RETURN.
    ELSEIF resource-nav IS NOT INITIAL.
      name = zcl_acap_expand=>nav_of( entity = service-entities[ name = name ] name = resource-nav )-target.
    ENDIF.
    READ TABLE service-entities INTO DATA(entity) WITH KEY name = name.
    IF name IS INITIAL OR sy-subrc <> 0.
      RETURN.
    ENDIF.
    DATA(tree) = zcl_axp_json_tree=>parse( reply-body ).
    DATA(is_list) = abap_false.
    IF tree->has( `value` ).
      is_list = xsdbool( tree->get( `value` )->get_kind( ) = zif_axp_json_node=>kind-array ).
    ENDIF.
    IF is_list = abap_false.
      reply-body = full( node = tree entity = entity service = service )->stringify( ).
      RETURN.
    ENDIF.
    DATA(rows) = tree->get( `value` ).
    DATA(list) = zcl_axp_json_tree=>array( ).
    DO rows->size( ) TIMES.
      list->add( full( node = rows->at( sy-index ) entity = entity service = service ) ).
    ENDDO.
    tree->set( name = `value` value = list ).
    reply-body = tree->stringify( ).
  ENDMETHOD.


  METHOD full.
    result = zcl_axp_json_tree=>object( ).
    IF node->has( `@odata.context` ).
      result->set( name = `@odata.context` value = node->get( `@odata.context` ) ).
    ENDIF.
    result->set( name = `@odata.type` value = zcl_axp_json_tree=>text( |#{ service-name }.{ entity-name }| ) ).
    " without all keys there is no id
    DATA(id) = ``.
    DATA keys TYPE zif_acap_url=>ty_keys.
    LOOP AT entity-keys INTO DATA(key).
      DATA(field) = entity-fields[ name = key ].
      IF NOT node->has( field-prop ).
        CLEAR keys.
        EXIT.
      ENDIF.
      DATA(value) = node->get( field-prop ).
      APPEND VALUE #( field = key is_string = xsdbool( field-edm = `Edm.String` )
                      literal = COND #( WHEN value->get_kind( ) = zif_axp_json_node=>kind-string THEN value->as_string( )
                                        ELSE value->stringify( ) ) ) TO keys.
    ENDLOOP.
    IF keys IS NOT INITIAL.
      id = entity-name && COND string( WHEN entity-singleton = abap_false THEN zcl_acap_query=>key_text( entity = entity keys = keys ) ).
      result->set( name = `@odata.id` value = zcl_axp_json_tree=>text( id ) ).
      result->set( name = `@odata.editLink` value = zcl_axp_json_tree=>text( id ) ).
    ENDIF.
    LOOP AT node->names( ) INTO DATA(name) WHERE table_line <> `@odata.context`.
      DATA(member) = node->get( name ).
      READ TABLE entity-fields INTO field WITH KEY prop = name.
      IF sy-subrc = 0.
        " JSON itself says what these are
        IF field-edm <> `Edm.String` AND field-edm <> `Edm.Boolean` AND field-edm <> `Edm.Double` AND field-edm IS NOT INITIAL
            AND member->get_kind( ) <> zif_axp_json_node=>kind-null.
          result->set( name = name && `@odata.type` value = zcl_axp_json_tree=>text( `#` && replace( val = field-edm sub = `Edm.` with = `` ) ) ).
        ENDIF.
        result->set( name = name value = member ).
        CONTINUE.
      ENDIF.
      READ TABLE entity-collections INTO DATA(nav) WITH KEY name = name.
      IF sy-subrc <> 0.
        READ TABLE entity-associations INTO nav WITH KEY name = name.
        IF sy-subrc <> 0.
          result->set( name = name value = member ).
          CONTINUE.
        ENDIF.
      ENDIF.
      DATA(target) = service-entities[ name = nav-target ].
      CASE member->get_kind( ).
        WHEN zif_axp_json_node=>kind-object.
          member = full( node = member entity = target service = service ).
        WHEN zif_axp_json_node=>kind-array.
          DATA(list) = zcl_axp_json_tree=>array( ).
          DO member->size( ) TIMES.
            list->add( full( node = member->at( sy-index ) entity = target service = service ) ).
          ENDDO.
          member = list.
      ENDCASE.
      result->set( name = name value = member ).
    ENDLOOP.
    IF id IS INITIAL.
      RETURN.
    ENDIF.
    LOOP AT entity-collections INTO nav.
      result->set( name = nav-name && `@odata.associationLink` value = zcl_axp_json_tree=>text( |{ id }/{ nav-name }/$ref| ) ).
      result->set( name = nav-name && `@odata.navigationLink` value = zcl_axp_json_tree=>text( |{ id }/{ nav-name }| ) ).
    ENDLOOP.
    LOOP AT entity-associations INTO nav.
      result->set( name = nav-name && `@odata.associationLink` value = zcl_axp_json_tree=>text( |{ id }/{ nav-name }/$ref| ) ).
      result->set( name = nav-name && `@odata.navigationLink` value = zcl_axp_json_tree=>text( |{ id }/{ nav-name }| ) ).
    ENDLOOP.
    LOOP AT service-operations INTO DATA(op) WHERE entity = entity-name AND collection = abap_false.
      DATA(call) = zcl_axp_json_tree=>object( ).
      call->set( name = `title` value = zcl_axp_json_tree=>text( op-name ) ).
      call->set( name = `target` value = zcl_axp_json_tree=>text( |{ id }/{ service-name }.{ op-name }| ) ).
      result->set( name = |#{ service-name }.{ op-name }| value = call ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
