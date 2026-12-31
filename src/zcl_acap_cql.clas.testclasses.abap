CLASS lcl_setup DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.


" a projection with calculated fields and conditions over the test tables
CLASS lcl_service DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_service IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service Sales` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  createdAt` )
      ( `  association Items : Items[] on orderId = orderId` )
      ( `@cds.search: { label }` )
      ( `entity Items as projection on zr_acaptestitem {` )
      ( `  key orderId, key itemNo, product, quantity, price,` )
      ( `  quantity * price as amount : Decimal(15,2) @title: 'Amount',` )
      ( `  product || ' (' || Order.customer || ')' as label : String(80),` )
      ( `  case when quantity > 5 then 'many' when quantity = 0 then null else 'few' end as volume,` )
      ( `  quantity - 1 as rest,` )
      ( `  coalesce(Order.customer, 'nobody') as buyer,` )
      ( `  'X1' as fixed,` )
      ( `  Order.createdAt` )
      ( `} where product <> 'secret' and (Order.customer is null or Order.customer not like 'Z%')` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `entity Big as projection on zr_acaptestitem where price >= 10.5 and quantity between 1 and 100` )
      ( `  key orderId, itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `entity Mine as projection on zr_acaptestorder { key orderId } where createdBy = $user and createdAt > '2026-01-01T00:00:00Z'` ) ).
  ENDMETHOD.
ENDCLASS.

CLASS lcl_setup IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/s` handler = NEW lcl_service( ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_projection DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_case,
        url TYPE string,
        "! part of the answer
        has TYPE string,
      END OF ty_case,
      ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    METHODS setup.
    METHODS insert_data.
    METHODS teardown.
    METHODS reads FOR TESTING.
    METHODS functions FOR TESTING.
    METHODS writes FOR TESTING.
    METHODS run IMPORTING cases TYPE ty_cases.
ENDCLASS.


CLASS ltc_projection IMPLEMENTATION.

  METHOD setup.
    insert_data( ).
  ENDMETHOD.


  METHOD insert_data.
    DATA(user) = cl_abap_context_info=>get_user_technical_name( ).
    INSERT zr_acaptestorder FROM TABLE @( VALUE #(
      ( orderid = 'UT_Q1' customer = 'Ada' total = 1 createdat = CONV utclong( `2026-05-06 07:08:09.2500000` ) createdby = user )
      ( orderid = 'UT_Q2' customer = 'Zoe' total = 2 createdat = CONV utclong( `2025-05-06 07:08:09.0000000` ) createdby = user ) ) ).
    INSERT zr_acaptestitem FROM TABLE @( VALUE #(
      ( orderid = 'UT_Q1' itemno = '0001' product = 'pen' quantity = 10 price = '1.25' )
      ( orderid = 'UT_Q1' itemno = '0002' product = 'desk' quantity = 2 price = '100' )
      ( orderid = 'UT_Q1' itemno = '0003' product = 'secret' quantity = 2 price = '10' )
      ( orderid = 'UT_Q1' itemno = '0004' product = 'cap' quantity = 0 price = '10.5' )
      ( orderid = 'UT_Q2' itemno = '0001' product = 'ink' quantity = 2 price = '10' )
      ( orderid = 'UT_Q3' itemno = '0001' product = 'orphan' quantity = 1 price = '1' ) ) ).
  ENDMETHOD.


  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.


  METHOD run.
    DATA(client) = NEW zcl_axp_test_client( NEW lcl_setup( ) ).
    DATA failures TYPE string_table.
    LOOP AT cases INTO DATA(case).
      DATA(answer) = client->get( `/s/` && case-url ).
      IF find( val = answer->body sub = case-has ) < 0 OR answer->status >= 500.
        APPEND |{ case-url } -> { answer->status } { substring( val = answer->body len = nmin( val1 = strlen( answer->body ) val2 = 300 ) ) }| TO failures.
      ENDIF.
      " an error undoes everything, the test data too
      IF answer->status >= 400.
        insert_data( ).
      ENDIF.
      " all the same when the declaration is wrong
      IF answer->body CS `declaration is wrong`.
        EXIT.
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( concat_lines_of( table = failures sep = ` ### ` ) ).
  ENDMETHOD.


  METHOD reads.
    run( VALUE #(
      ( url = `Items(orderId='UT_Q1',itemNo='0001')` has = `"amount":12.5,"label":"pen (Ada)","volume":"many","rest":9,"buyer":"Ada","fixed":"X1","createdAt":"2026-05-06T07:08:09.25` )
      ( url = `Items(orderId='UT_Q1',itemNo='0004')?$select=volume` has = `"volume":null` )
      ( url = `Items(orderId='UT_Q3',itemNo='0001')?$select=label,buyer` has = `"label":null,"buyer":"nobody"` )
      " rows that where leaves out do not exist, whichever way they are asked for
      ( url = `Items(orderId='UT_Q1',itemNo='0003')` has = `does not exist` )
      ( url = `Items(orderId='UT_Q2',itemNo='0001')` has = `does not exist` )
      ( url = `Items/$count?$filter=startswith(orderId,'UT_Q')` has = `4` )
      ( url = `Orders('UT_Q1')/Items/$count` has = `3` )
      ( url = `Orders('UT_Q1')?$expand=Items($select=label)` has = `"label":"desk (Ada)"` )
      ( url = `Orders?$filter=Items/any(i:i/product eq 'secret')&$count=true` has = `"@odata.count":0` )
      ( url = `Items?$filter=amount gt 100 and startswith(orderId,'UT_Q')&$select=amount` has = `[{"amount":200` )
      ( url = `Items?$filter=startswith(orderId,'UT_Q')&$orderby=amount desc&$top=1&$select=product` has = `"product":"desk"` )
      ( url = `Items?$search=pen&$filter=startswith(orderId,'UT_Q')&$select=label` has = `"label":"pen (Ada)"` )
      ( url = `Items?$apply=filter(startswith(orderId,'UT_Q'))/groupby((volume),aggregate(amount with sum as total))` has = `"volume":"few","total":201` )
      ( url = `Big?$filter=startswith(orderId,'UT_Q')&$select=itemNo&$count=true` has = `"@odata.count":1` )
      ( url = `Mine?$filter=startswith(orderId,'UT_Q')` has = `"value":[{"orderId":"UT_Q1"}]` )
      ( url = `$metadata` has = `<Property Name="amount" Type="Edm.Decimal" Precision="15" Scale="2"` ) ) ).
  ENDMETHOD.


  METHOD functions.
    run( VALUE #(
      ( url = `Orders?$filter=startswith(orderId,'UT_Q') and time(createdAt) eq 07:08:09&$count=true` has = `"@odata.count":2` )
      ( url = `Orders?$filter=startswith(orderId,'UT_Q') and fractionalseconds(createdAt) gt 0.1&$count=true` has = `"@odata.count":1` )
      ( url = `Orders?$filter=startswith(orderId,'UT_Q') and totaloffsetminutes(createdAt) eq 0&$count=true` has = `"@odata.count":2` )
      ( url = `Orders?$filter=startswith(orderId,'UT_Q') and tolower(customer) in ('ada','bob')&$count=true` has = `"@odata.count":1` )
      ( url = `Orders?$filter=startswith(orderId,'UT_Q') and year(createdAt) in (2025,2024)&$count=true` has = `"@odata.count":1` )
      ( url = `Orders?$filter=startswith(orderId,'UT_Q') and case(customer eq 'Ada':1,true:2) eq 1&$count=true` has = `"@odata.count":1` )
      ( url = `Orders?$filter=orderId eq 'UT_Q1'&$compute=case(customer eq 'Ada':'yes',true:'no') as known` has = `"known":"yes"` )
      ( url = `Orders?$filter=orderId eq 'UT_Q2'&$compute=case(customer eq 'Ada':'yes') as known` has = `"known":null` )
      ( url = `Orders?$filter=startswith(orderId,'UT_Q') and Items/$count($filter=quantity gt 5) eq 1&$count=true` has = `"@odata.count":1` )
      ( url = `Orders?$filter=startswith(orderId,'UT_Q') and Items/$count($filter= quantity gt 1 and Order/customer eq 'Ada') eq 2&$count=true` has = `"@odata.count":1` )
      ( url = `Orders?$filter=startswith($it/orderId,'UT_Q') and Items/any(i:i/buyer eq $it/customer)&$count=true` has = `"@odata.count":1` ) ) ).
  ENDMETHOD.


  METHOD writes.
    DATA(client) = NEW zcl_axp_test_client( NEW lcl_setup( ) ).
    DATA(answer) = client->request( method = `PATCH` url = `/s/Items(orderId='UT_Q1',itemNo='0003')` body = `{"quantity":3}`
                                    headers = VALUE #( ( name = `content-type` value = `application/json` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = answer->status exp = 404 ).
  ENDMETHOD.

ENDCLASS.
