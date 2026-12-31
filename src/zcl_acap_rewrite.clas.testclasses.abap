" URLs that stand for other requests, and how much control information an answer has
CLASS lcl_service DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_service IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service S` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `  association Parent : Orders on customer = orderId` )
      ( `  association Children : Orders[] on orderId = customer` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `@upsert` )
      ( `entity Types as projection on zr_acaptesttypes` )
      ( `  key id, uuid, alarm, countI` )
      ( `entity Stamps as projection on zr_acaptesttypes` )
      ( `  key id, stamp, born` ) ).
  ENDMETHOD.

  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/s` handler = NEW lcl_service( ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_rewrite DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    TYPES: BEGIN OF ty_case,
             method TYPE string,
             url    TYPE string,
             body   TYPE string,
             prefer TYPE string,
             status TYPE i,
             has    TYPE string,
             "! then read this and expect that
             url2   TYPE string,
             has2   TYPE string,
           END OF ty_case,
           ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    METHODS setup.
    METHODS insert_data.
    METHODS teardown.
    METHODS entity_by_id FOR TESTING.
    METHODS filter_segment FOR TESTING.
    METHODS each FOR TESTING.
    METHODS references FOR TESTING.
    METHODS delta FOR TESTING.
    METHODS upsert_keys FOR TESTING.
    METHODS metadata_levels FOR TESTING.
    "! Every case starts with the same rows
    METHODS check IMPORTING cases TYPE ty_cases.
ENDCLASS.

CLASS ltc_rewrite IMPLEMENTATION.
  METHOD setup.
    insert_data( ).
  ENDMETHOD.

  METHOD insert_data.
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    DATA items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    zcl_acap_mock=>discard( ).
    " 2 and 3 are children of 1
    orders = VALUE #( ( orderId = `UT_1` customer = `TOP` total = 10 ) ( orderId = `UT_2` customer = `UT_1` total = 30 )
                      ( orderId = `UT_3` customer = `UT_1` total = 20 ) ).
    items = VALUE #( ( orderId = `UT_1` itemNo = 1 product = `pen` quantity = 5 price = 2 )
                     ( orderId = `UT_1` itemNo = 2 product = `cap` quantity = 7 price = 3 )
                     ( orderId = `UT_2` itemNo = 1 product = `pen` quantity = 1 price = 4 ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = items ).
  ENDMETHOD.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

  METHOD check.
    DATA failures TYPE string_table.
    DATA(client) = NEW zcl_axp_test_client( NEW lcl_service( ) ).
    LOOP AT cases INTO DATA(case).
      insert_data( ).
      DATA(headers) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `application/json` ) ).
      IF case-prefer IS NOT INITIAL.
        INSERT VALUE #( name = `prefer` value = case-prefer ) INTO TABLE headers.
      ENDIF.
      DATA(answer) = client->request( method = COND #( WHEN case-method IS INITIAL THEN `GET` ELSE case-method )
                                      url = `/s/` && case-url body = case-body headers = headers ).
      IF answer->status <> case-status OR NOT contains( val = `.` && answer->body sub = COND string( WHEN case-has IS INITIAL THEN `.` ELSE case-has ) ).
        APPEND |{ case-method } { case-url } -> { answer->status } { answer->body }| TO failures.
      ENDIF.
      IF case-url2 IS NOT INITIAL.
        answer = client->get( `/s/` && case-url2 ).
        IF find( val = answer->body sub = case-has2 ) < 0.
          APPEND |{ case-method } { case-url } then { case-url2 } -> { answer->status } { answer->body }| TO failures.
        ENDIF.
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( concat_lines_of( table = failures sep = ` ### ` ) ).
  ENDMETHOD.

  METHOD entity_by_id.
    check( VALUE #(
      ( url = `$entity?$id=Orders('UT_2')&$select=orderId` status = 200 has = `{"@odata.context":"$metadata#Orders(orderId)/$entity","orderId":"UT_2"}` )
      ( url = `$entity?$id=http://host/s/Orders('UT_2')&$select=orderId` status = 200 has = `"orderId":"UT_2"}` )
      ( url = `$entity` status = 400 has = `needs $id` )
      ( url = `$entity?$id=Orders` status = 400 has = `not the URL of an entity` )
      ( url = `$entity?$id=Orders('UT_9')` status = 404 has = `does not exist` ) ) ).
  ENDMETHOD.

  METHOD filter_segment.
    check( VALUE #(
      ( url = `Orders/$filter(customer eq 'UT_1')?$select=orderId` status = 200 has = `[{"orderId":"UT_2"},{"orderId":"UT_3"}]` )
      ( url = `Orders/$filter(customer%20eq%20'UT_1')/$filter(total%20gt%2025)?$select=orderId` status = 200 has = `[{"orderId":"UT_2"}]` )
      ( url = `Orders/$filter(customer eq 'UT_1')/$count` status = 200 has = `2` )
      ( url = `Orders/$filter(customer eq 'UT_1')?$filter=total lt 25&$select=orderId` status = 200 has = `[{"orderId":"UT_3"}]` )
      ( url = `Orders/$filter(@f)?@f=customer eq 'UT_1' and total gt 25&$select=orderId` status = 200 has = `[{"orderId":"UT_2"}]` )
      ( url = `Orders('UT_1')/Items/$filter(quantity gt 6)?$select=itemNo` status = 200 has = `[{"itemNo":"0002"}]` )
      ( url = `Orders/$filter(contains(customer,')'))/$count` status = 200 has = `0` )
      ( url = `Orders('UT_1')/$filter(total gt 1)` status = 400 has = `belongs to a collection` )
      ( url = `Orders/$filter(total` status = 400 has = `/$filter(` ) ) ).
  ENDMETHOD.

  METHOD each.
    check( VALUE #(
      ( method = `PATCH` url = `Orders/$filter(customer eq 'UT_1')/$each` body = `{"total":"99"}` status = 204
        url2 = `Orders?$filter=startswith(orderId,'UT_') and total eq 99&$select=orderId` has2 = `[{"orderId":"UT_2"},{"orderId":"UT_3"}]` )
      ( method = `PATCH` url = `Orders('UT_1')/Items/$each` body = `{"quantity":8}` prefer = `return=representation` status = 200
        has = `"itemNo":"0002","product":"cap","quantity":8` )
      ( method = `DELETE` url = `Orders/$filter(startswith(orderId,'UT_') and total gt 15)/$each` status = 204
        url2 = `Orders?$filter=startswith(orderId,'UT_')&$select=orderId` has2 = `[{"orderId":"UT_1"}]` )
      ( method = `PATCH` url = `Orders/$filter(customer eq 'NOPE')/$each` body = `{"total":"99"}` status = 204 )
      " however the condition is written, it must not get lost
      ( method = `DELETE` url = `Orders('UT_1')/Items/$each?%24filter=quantity gt 6` status = 204
        url2 = `Orders('UT_1')/Items?$select=itemNo` has2 = `"value":[{"itemNo":"0001"}]` )
      ( method = `DELETE` url = `Orders('UT_1')/Items/$each?filter=quantity gt 6` status = 204
        url2 = `Orders('UT_1')/Items?$select=itemNo` has2 = `"value":[{"itemNo":"0001"}]` )
      ( method = `DELETE` url = `Orders('UT_1')/Items/$each?$filter=quantity gt @q&@q=6` status = 204
        url2 = `Orders('UT_1')/Items?$select=itemNo` has2 = `"value":[{"itemNo":"0001"}]` )
      ( method = `DELETE` url = `Orders('UT_1')/Items/$each?$top=1` status = 400 has = `not $top` )
      ( method = `PUT` url = `Orders/$each` body = `{}` status = 405 has = `$each takes` )
      ( method = `DELETE` url = `Orders('UT_1')/$each` status = 400 has = `belongs to a collection` )
      ( method = `PATCH` url = `Orders/$filter(customer eq 'UT_1')/$each` body = `{"nope":1}` status = 400 has = `nope` ) ) ).
  ENDMETHOD.

  METHOD references.
    check( VALUE #(
      ( url = `Orders/$ref?$filter=customer eq 'UT_1'&$count=true` status = 200
        has = `{"@odata.context":"../$metadata#Collection($ref)","@odata.count":2,"value":[{"@odata.id":"Orders('UT_2')"},{"@odata.id":"Orders('UT_3')"}]}` )
      ( url = `Orders('UT_2')/Parent/$ref` status = 200 has = `$metadata#$ref","@odata.id":"Orders('UT_1')"}` )
      ( url = `Orders('UT_1')/Parent/$ref` status = 204 )
      ( url = `Orders('UT_1')/Items/$ref` status = 200 has = `[{"@odata.id":"Items(orderId='UT_1',itemNo='0001')"}` )
      ( method = `PUT` url = `Orders('UT_3')/Parent/$ref` body = `{"@odata.id":"Orders('UT_2')"}` status = 204
        url2 = `Orders('UT_3')?$select=customer` has2 = `"customer":"UT_2"` )
      ( method = `DELETE` url = `Orders('UT_3')/Parent/$ref` status = 204 url2 = `Orders('UT_3')?$select=customer` has2 = `"customer":""` )
      ( method = `POST` url = `Orders('UT_2')/Children/$ref` body = `{"@odata.id":"Orders('UT_3')"}` status = 204
        url2 = `Orders('UT_3')?$select=customer` has2 = `"customer":"UT_2"` )
      ( method = `DELETE` url = `Orders('UT_1')/Children/$ref?$id=Orders('UT_3')` status = 204
        url2 = `Orders('UT_1')/Children?$select=orderId` has2 = `"value":[{"orderId":"UT_2"}]` )
      ( method = `DELETE` url = `Orders('UT_1')/Children('UT_2')/$ref` status = 204
        url2 = `Orders('UT_1')/Children?$select=orderId` has2 = `"value":[{"orderId":"UT_3"}]` )
      ( method = `DELETE` url = `Orders('UT_2')/Children/$ref?$id=Orders('UT_3')` status = 404 has = `is not in Children` )
      ( method = `POST` url = `Orders('UT_2')/Children/$ref` body = `{"@odata.id":"Items(orderId='UT_1',itemNo='0001')"}` status = 400 has = `is not one of Orders` )
      ( method = `POST` url = `Orders('UT_2')/Parent/$ref` body = `{"@odata.id":"Orders('UT_3')"}` status = 405 has = `leads to one entity` )
      ( method = `POST` url = `Orders('UT_2')/Items/$ref` body = `{"@odata.id":"Items(orderId='UT_1',itemNo='0001')"}` status = 405 has = `is a composition` )
      ( method = `PUT` url = `Orders('UT_3')/Parent/$ref` body = `{}` status = 400 has = `Send the other entity` ) ) ).
  ENDMETHOD.

  METHOD delta.
    check( VALUE #(
      ( method = `PATCH` url = `Orders` prefer = `return=representation` status = 200
        body = `{"@odata.context":"$metadata#Orders/$delta","value":[{"orderId":"UT_1","total":"11"},{"orderId":"UT_7","customer":"new"},{"@removed":{},"orderId":"UT_3"}]}`
        has = `"@removed":{"reason":"deleted"},"@id":"Orders('UT_3')"}`
        url2 = `Orders?$filter=startswith(orderId,'UT_')&$select=orderId,total`
        has2 = `[{"orderId":"UT_1","total":11},{"orderId":"UT_2","total":30},{"orderId":"UT_7","total":0}]` )
      ( method = `PATCH` url = `Orders` status = 204
        body = `{"@odata.context":"$metadata#Orders/$delta","value":[{"@context":"#Orders/$link","source":"Orders('UT_3')","relationship":"Parent","target":"Orders('UT_2')"},`
            && `{"@context":"#Orders/$deletedLink","source":"Orders('UT_1')","relationship":"Children","target":"Orders('UT_2')"}]}`
        url2 = `Orders?$filter=startswith(orderId,'UT_')&$select=orderId,customer`
        has2 = `{"orderId":"UT_2","customer":""},{"orderId":"UT_3","customer":"UT_2"}` )
      ( method = `PATCH` url = `Orders` prefer = `return=representation` status = 400
        body = `{"@odata.context":"$metadata#Orders/$delta","value":[{"@removed":{}}]}` has = `does not name all keys` ) ) ).
    " continue-on-error: nothing here succeeds, so nothing is committed
    check( VALUE #(
      ( method = `PATCH` url = `Orders` prefer = `odata.continue-on-error` status = 200
        body = `{"@odata.context":"$metadata#Orders/$delta","value":[{"orderId":"UT_1","nope":1},{"@removed":{},"orderId":"UT_9"}]}`
        has = `"@Core.DataModificationException":{"failedOperation":"update","responseCode":400` ) ) ).
  ENDMETHOD.

  METHOD upsert_keys.
    " the keys of the URL become values of the new row, whatever their type
    DATA(key) = `Types(id='UT_1',uuid=1b2c3d4e-0000-4000-8000-123456789abc,alarm=08:30:00,countI=7)`.
    check( VALUE #(
      ( method = `POST` url = `Stamps` body = `{"id":"UT_2","stamp":"2026-12-31T08:30:00Z","born":"2026-01-02","name":"new"}` status = 201
        url2 = `Stamps(id='UT_2',stamp=2026-12-31T08:30:00Z,born=2026-01-02)` has2 = `"name":"new"` )
      ( method = `PUT` url = key body = `{"name":"new"}` status = 201 has = `"name":"new"` url2 = key has2 = `"alarm":"08:30:00","countI":7` ) ) ).
  ENDMETHOD.

  METHOD metadata_levels.
    check( VALUE #(
      ( url = `Orders('UT_1')?$select=orderId,total&$format=application/json;odata.metadata=none` status = 200 has = `{"orderId":"UT_1","total":10}` )
      ( url = `Orders?$filter=startswith(orderId,'UT_')&$select=orderId&$top=1&$count=true&$format=json;metadata=none` status = 200
        has = `{"@odata.count":3,"value":[{"orderId":"UT_1"}]` )
      ( url = `Orders('UT_1')?$select=orderId,total&$format=application/json;odata.metadata=full` status = 200
        has = `"@odata.type":"#S.Orders","@odata.id":"Orders('UT_1')","@odata.editLink":"Orders('UT_1')","orderId":"UT_1","total@odata.type":"#Decimal","total":10` )
      ( url = `Orders('UT_1')?$select=orderId&$expand=Items($select=itemNo,orderId)&$format=application/json;odata.metadata=full` status = 200
        has = `"Items":[{"@odata.type":"#S.Items","@odata.id":"Items(orderId='UT_1',itemNo='0001')"` )
      ( url = `Orders('UT_1')?$select=orderId&$format=application/json;odata.metadata=full` status = 200
        has = `"Parent@odata.navigationLink":"Orders('UT_1')/Parent"` ) ) ).
  ENDMETHOD.
ENDCLASS.
