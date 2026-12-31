"! Changes another column of the row while a write is under way, and counts its calls
CLASS ltd_other_writer DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_acap_handler.
    DATA calls TYPE i.
ENDCLASS.


CLASS ltd_other_writer IMPLEMENTATION.

  METHOD zif_acap_handler~handle.
    calls = calls + 1.
    IF context->event = zif_acap_handler=>event-update.
      UPDATE zr_acaptestorder SET customer = 'changed elsewhere' WHERE orderid = 'UT_W1'.
    ENDIF.
  ENDMETHOD.

ENDCLASS.


" the checks of a declaration: targets that exist, values that are unique, own texts
CLASS lcl_checked DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_checked IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service S` )
      ( `@assert.unique.names: [ Code, total ]` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  customer @mandatory @mandatory.message: 'Who ordered it?' @assert.format: '[A-Z].*' @assert.format.message: 'Begin with a capital'` )
      ( `  total    @assert.range: { $value: [0, 100], message: 'From 0 to 100' }` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `  association Code  : Codes on customer = codeId @assert.target @assert.target.message: 'No such code'` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` )
      ( `  association Code : Codes on product = codeId @assert.target` )
      ( `entity Codes as projection on zr_acaptestcode where text <> 'old'` )
      ( `  key codeId` ) ).
  ENDMETHOD.

  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/s` handler = NEW lcl_checked( ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_checks DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS teardown.
    METHODS insert_data.
    METHODS checks FOR TESTING.
ENDCLASS.

CLASS ltc_checks IMPLEMENTATION.
  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

  METHOD insert_data.
    INSERT zr_acaptestcode FROM TABLE @( VALUE #( ( codeid = 'Ada' text = 'new' ) ( codeid = 'Bob' text = 'new' ) ( codeid = 'Zoe' text = 'old' ) ) ).
    INSERT zr_acaptestorder FROM TABLE @( VALUE #( ( orderid = 'UT_C1' customer = 'Ada' total = 1 ) ( orderid = 'UT_C2' customer = 'Gone' total = 2 ) ) ).
  ENDMETHOD.

  METHOD checks.
    TYPES: BEGIN OF ty_case,
             method TYPE string,
             url    TYPE string,
             body   TYPE string,
             status TYPE i,
             has    TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    DATA failures TYPE string_table.
    DATA(client) = NEW zcl_axp_test_client( NEW lcl_checked( ) ).
    LOOP AT VALUE ty_cases(
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","customer":"Bob","total":1}` status = 201 has = `"UT_C3"` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","customer":"Nobody","total":1}` status = 400 has = `"message":"No such code","target":"customer"` )
        " a code that the projection leaves out
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","customer":"Zoe","total":1}` status = 400 has = `No such code` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","total":1}` status = 400 has = `"message":"Who ordered it?","target":"customer"` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","customer":"ada","total":1}` status = 400 has = `Begin with a capital` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","customer":"Ada","total":101}` status = 400 has = `From 0 to 100` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","customer":"Ada","total":1}` status = 409 has = `"code":"UNIQUE_CONSTRAINT_VIOLATION"` )
        " an empty value is null: it never collides
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","customer":"Ada","total":0}` status = 201 has = `UT_C3` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","customer":"Ada","total":3,"Items":[{"itemNo":"0001","product":"Nope"}]}` status = 400 has = `Value doesn't exist` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_C3","customer":"Ada","total":3,"Items":[{"itemNo":"0001","product":"Bob"},{"itemNo":"0002"}]}` status = 201 has = `UT_C3` )
        ( method = `PATCH` url = `Orders('UT_C2')` body = `{"customer":"Ada","total":1}` status = 409 has = `customer, total` )
        ( method = `PATCH` url = `Orders('UT_C1')` body = `{"customer":"Ada","total":1}` status = 200 has = `UT_C1` )
        " a link that was wrong before does not stop the change of another field
        ( method = `PATCH` url = `Orders('UT_C2')` body = `{"total":5}` status = 200 has = `UT_C2` )
        ( method = `PATCH` url = `Orders('UT_C1')` body = `{"customer":"Nobody"}` status = 400 has = `No such code` ) ) INTO DATA(case).
      zcl_acap_mock=>discard( ).
      insert_data( ).
      DATA(answer) = client->request( method = case-method url = `/s/` && case-url body = case-body
                                      headers = VALUE #( ( name = `content-type` value = `application/json` ) ( name = `prefer` value = `return=representation` ) ) ).
      IF answer->status <> case-status OR find( val = answer->body sub = case-has ) < 0.
        APPEND |{ case-method } { case-url } { case-body } -> { answer->status } { answer->body }| TO failures.
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( concat_lines_of( table = failures sep = ` ### ` ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_write DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    DATA service TYPE zif_acap_model=>ty_service.
    METHODS setup RAISING cx_static_check.
    METHODS teardown.
    METHODS patch_writes_what_changed FOR TESTING RAISING cx_static_check.
    METHODS delete_takes_all_below FOR TESTING RAISING cx_static_check.
    METHODS delete_calls_child_handlers FOR TESTING RAISING cx_static_check.
    METHODS too_many_items FOR TESTING RAISING cx_static_check.
    METHODS children_with_handlers FOR TESTING RAISING cx_static_check.
    METHODS hidden_columns_stay FOR TESTING RAISING cx_static_check.
    METHODS replaced_children_keep_hidden FOR TESTING RAISING cx_static_check.
    METHODS hidden_in_expand FOR TESTING RAISING cx_static_check.
    METHODS keys_only_can_be_locked FOR TESTING RAISING cx_static_check.
    "! The same tables, with columns left out of every projection
    METHODS partly_hidden
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service
      RAISING   cx_static_check.
    METHODS keys
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_keys.
    METHODS left
      RETURNING VALUE(result) TYPE i.
ENDCLASS.


CLASS ltc_write IMPLEMENTATION.

  METHOD setup.
    service = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
        ( `entity Notes as projection on zr_acaptestnote` ) ( `key orderId, itemNo, noteNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    DATA items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    DATA notes TYPE STANDARD TABLE OF zr_acaptestnote WITH EMPTY KEY.
    orders = VALUE #( ( orderId = `UT_W1` customer = `first` total = 1 ) ).
    items = VALUE #( ( orderId = `UT_W1` itemNo = 1 ) ( orderId = `UT_W1` itemNo = 2 ) ).
    notes = VALUE #( ( orderId = `UT_W1` itemNo = 1 noteNo = 1 ) ( orderId = `UT_W1` itemNo = 2 noteNo = 1 ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = items ).
    zcl_acap_mock=>insert( table = `zr_acaptestnote` data = notes ).
  ENDMETHOD.


  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.


  METHOD keys.
    result = VALUE #( ( field = `orderid` literal = `UT_W1` is_string = abap_true ) ).
  ENDMETHOD.


  METHOD left.
    SELECT COUNT( * ) FROM zr_acaptestorder WHERE orderid = 'UT_W1' INTO @DATA(orders).
    SELECT COUNT( * ) FROM zr_acaptestitem WHERE orderid = 'UT_W1' INTO @DATA(items).
    SELECT COUNT( * ) FROM zr_acaptestnote WHERE orderid = 'UT_W1' INTO @DATA(notes).
    result = orders + items + notes.
  ENDMETHOD.


  METHOD patch_writes_what_changed.
    DATA(other) = NEW ltd_other_writer( ).
    DATA(writer) = NEW zcl_acap_write(
      service  = service
      handlers = VALUE #( ( phase = zif_acap_handler=>phase-before entity = `Orders` handler = other ) )
      request  = VALUE #( ) ).
    writer->update( entity     = service-entities[ name = `Orders` ]
                    keys       = keys( )
                    body       = zcl_acap_body=>parse( content_type = `application/json` text = `{"total":7}` )
                    replace    = abap_false
                    conditions = VALUE #( ) ).
    SELECT SINGLE customer, total FROM zr_acaptestorder WHERE orderid = 'UT_W1' INTO @DATA(stored).
    " the column the PATCH did not touch keeps what was written meanwhile
    cl_abap_unit_assert=>assert_equals( exp = `changed elsewhere` act = condense( CONV string( stored-customer ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 7 act = CONV i( stored-total ) ).
  ENDMETHOD.


  METHOD delete_takes_all_below.
    cl_abap_unit_assert=>assert_equals( exp = 5 act = left( ) ).
    NEW zcl_acap_write( service = service handlers = VALUE #( ) request = VALUE #( ) )->delete(
      entity = service-entities[ name = `Orders` ] keys = keys( ) conditions = VALUE #( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = left( ) ).
  ENDMETHOD.


  METHOD too_many_items.
    DATA(writer) = NEW zcl_acap_write( service = service handlers = VALUE #( ) request = VALUE #( ) max_items = 1 ).
    TRY.
        writer->update( entity     = service-entities[ name = `Orders` ]
                        keys       = keys( )
                        body       = zcl_acap_body=>parse( content_type = `application/json`
                                                           text         = `{"Items@delta":[{"itemNo":"1"},{"itemNo":"2"}]}` )
                        replace    = abap_false
                        conditions = VALUE #( ) ).
        cl_abap_unit_assert=>fail( `two items are one too many` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 413 act = error->status ).
    ENDTRY.
  ENDMETHOD.


  METHOD partly_hidden.
    result = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder { key orderId, total }` )
        ( `changedAt @cds.on.insert: $now @cds.on.update: $now` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem excluding { price }` ) ( `key orderId, itemNo` )
        ( `composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
        ( `entity Notes as projection on zr_acaptestnote { key orderId, key itemNo, key noteNo }` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
  ENDMETHOD.


  METHOD hidden_columns_stay.
    DATA(hiding) = partly_hidden( ).
    DATA(writer) = NEW zcl_acap_write( service = hiding handlers = VALUE #( ) request = VALUE #( ) ).
    LOOP AT VALUE string_table( ( `PATCH` ) ( `PUT` ) ) INTO DATA(method).
      writer->update( entity     = hiding-entities[ name = `Orders` ]
                      keys       = keys( )
                      body       = zcl_acap_body=>parse( content_type = `application/json` text = |\{"total":{ sy-tabix + 7 }\}| )
                      replace    = xsdbool( method = `PUT` )
                      " a hidden time of change is no precondition
                      conditions = VALUE #( if_unmodified_since = `Sun, 06 Nov 1994 08:49:37 GMT` ) ).
      SELECT SINGLE customer, total, changedat FROM zr_acaptestorder WHERE orderid = 'UT_W1' INTO @DATA(stored).
      cl_abap_unit_assert=>assert_equals( exp = `first` act = condense( CONV string( stored-customer ) ) msg = method ).
      cl_abap_unit_assert=>assert_not_initial( act = stored-changedat msg = method ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = 9 act = CONV i( stored-total ) ).
    " a PUT without a property clears it, and only it
    writer->update( entity = hiding-entities[ name = `Orders` ] keys = keys( ) replace = abap_true conditions = VALUE #( )
                    body   = zcl_acap_body=>parse( content_type = `application/json` text = `{}` ) ).
    SELECT SINGLE customer, total FROM zr_acaptestorder WHERE orderid = 'UT_W1' INTO @DATA(cleared).
    cl_abap_unit_assert=>assert_equals( exp = `first` act = condense( CONV string( cleared-customer ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = CONV i( cleared-total ) ).
    " the hidden column cannot be written
    TRY.
        writer->update( entity = hiding-entities[ name = `Orders` ] keys = keys( ) replace = abap_false conditions = VALUE #( )
                        body   = zcl_acap_body=>parse( content_type = `application/json` text = `{"customer":"x"}` ) ).
        cl_abap_unit_assert=>fail( `customer is hidden` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
    ENDTRY.
  ENDMETHOD.


  METHOD replaced_children_keep_hidden.
    UPDATE zr_acaptestitem SET price = 5 WHERE orderid = 'UT_W1'.
    UPDATE zr_acaptestnote SET notetext = 'secret' WHERE orderid = 'UT_W1'.
    DATA(hiding) = partly_hidden( ).
    " item 1 with its note is sent again, item 2 goes, item 3 is new
    NEW zcl_acap_write( service = hiding handlers = VALUE #( ) request = VALUE #( ) )->update(
      entity     = hiding-entities[ name = `Orders` ]
      keys       = keys( )
      body       = zcl_acap_body=>parse(
        content_type = `application/json`
        text         = `{"Items":[{"itemNo":"0001","product":"new","Notes":[{"noteNo":"01"},{"noteNo":"02"}]},{"itemNo":"0003"}]}` )
      replace    = abap_false
      conditions = VALUE #( ) ).
    SELECT itemno, product, price FROM zr_acaptestitem WHERE orderid = 'UT_W1' ORDER BY itemno INTO TABLE @DATA(items).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( items ) ).
    cl_abap_unit_assert=>assert_equals( exp = `new` act = condense( CONV string( items[ 1 ]-product ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 5 act = CONV i( items[ 1 ]-price ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = CONV i( items[ 2 ]-price ) ).
    SELECT noteno, notetext FROM zr_acaptestnote WHERE orderid = 'UT_W1' ORDER BY noteno INTO TABLE @DATA(notes).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( notes ) ).
    cl_abap_unit_assert=>assert_equals( exp = `secret` act = condense( CONV string( notes[ 1 ]-notetext ) ) ).
    cl_abap_unit_assert=>assert_initial( notes[ 2 ]-notetext ).
  ENDMETHOD.


  METHOD hidden_in_expand.
    DATA(hiding) = partly_hidden( ).
    DATA(orders) = hiding-entities[ name = `Orders` ].
    DATA(resource) = VALUE zif_acap_url=>ty_resource( entity = `Orders` has_key = abap_true keys = keys( ) depth = 1 ).
    DATA(answer) = NEW zcl_acap_read( )->read(
      service = hiding resource = resource ieee754 = abap_false
      options = zcl_acap_url=>parse_query( query_string = `$expand=Items` entity = orders ) ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = answer-status ).
    cl_abap_unit_assert=>assert_char_cp( act = answer-body exp = `*"Items":[{"orderid"*` ).
    cl_abap_unit_assert=>assert_false( xsdbool( contains( val = to_lower( answer-body ) sub = `price` ) ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( contains( val = to_lower( answer-body ) sub = `customer` ) ) ).
    cl_abap_unit_assert=>assert_initial( answer-modified ).
    " with rows to expand, the options inside are looked at
    LOOP AT VALUE string_table( ( `$filter=price eq 1` ) ( `$orderby=price` ) ( `$select=price` ) ( `$filter=Notes/any(n:n/notetext eq 'x')` ) )
         INTO DATA(option).
      TRY.
          NEW zcl_acap_read( )->read(
            service = hiding resource = resource ieee754 = abap_false
            options = zcl_acap_url=>parse_query( query_string = |$expand=Items({ option })| entity = orders ) ).
          cl_abap_unit_assert=>fail( |{ option } names a hidden column| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status msg = option ).
          cl_abap_unit_assert=>assert_char_cp( act = error->message exp = `*has no property*` ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.


  METHOD keys_only_can_be_locked.
    DATA(only_keys) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `entity Orders as projection on zr_acaptestorder { key orderId }` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(writer) = NEW zcl_acap_write(
      service  = only_keys
      handlers = VALUE #( ( phase = zif_acap_handler=>phase-before entity = `Orders` handler = NEW ltd_other_writer( ) ) )
      request  = VALUE #( ) ).
    cl_abap_unit_assert=>assert_true( writer->lock_for_write( entity = only_keys-entities[ 1 ] keys = keys( )
                                                              event  = zif_acap_handler=>event-update ) ).
    cl_abap_unit_assert=>assert_false( writer->lock_for_write(
      entity = only_keys-entities[ 1 ]
      keys   = VALUE #( ( field = `orderid` literal = `UT_NONE` is_string = abap_true ) )
      event  = zif_acap_handler=>event-update ) ).
  ENDMETHOD.


  METHOD children_with_handlers.
    " writes below the root lock the root first, two levels up for a note
    DATA(other) = NEW ltd_other_writer( ).
    DATA(writer) = NEW zcl_acap_write(
      service  = service
      handlers = VALUE #( ( phase = zif_acap_handler=>phase-before entity = `Items` handler = other )
                          ( phase = zif_acap_handler=>phase-before entity = `Notes` handler = other ) )
      request  = VALUE #( ) ).
    DATA(item) = VALUE zif_acap_url=>ty_keys( ( field = `orderid` literal = `UT_W1` is_string = abap_true )
                                              ( field = `itemno` literal = `1` is_string = abap_true ) ).
    DATA(note) = VALUE zif_acap_url=>ty_keys( BASE item ( field = `noteno` literal = `1` is_string = abap_true ) ).
    cl_abap_unit_assert=>assert_true( writer->lock_for_write( entity = service-entities[ name = `Notes` ]
                                                              keys   = note
                                                              event  = zif_acap_handler=>event-update ) ).
    writer->update( entity     = service-entities[ name = `Notes` ]
                    keys       = note
                    body       = zcl_acap_body=>parse( content_type = `application/json` text = `{}` )
                    replace    = abap_false
                    conditions = VALUE #( ) ).
    writer->create( entity = service-entities[ name = `Notes` ]
                    body   = zcl_acap_body=>parse( content_type = `application/json`
                                                   text         = `{"orderId":"UT_W1","itemNo":"1","noteNo":"2"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 6 act = left( ) ).
    writer->delete( entity = service-entities[ name = `Items` ] keys = item conditions = VALUE #( ) ).
    " the item and its two notes
    cl_abap_unit_assert=>assert_equals( exp = 3 act = left( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 5 act = other->calls ).
  ENDMETHOD.


  METHOD delete_calls_child_handlers.
    DATA(other) = NEW ltd_other_writer( ).
    NEW zcl_acap_write(
      service  = service
      handlers = VALUE #( ( phase = zif_acap_handler=>phase-before entity = `Notes`
                            event = zif_acap_handler=>event-delete handler = other ) )
      request  = VALUE #( ) )->delete(
      entity = service-entities[ name = `Orders` ] keys = keys( ) conditions = VALUE #( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = other->calls ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = left( ) ).
  ENDMETHOD.

ENDCLASS.
