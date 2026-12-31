" paths and counts in expressions, $search and $apply inside $expand
CLASS lcl_service DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    "! The @cds.search of Orders
    CLASS-DATA search TYPE string.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_service IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service S` )
      ( search )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `  association Notes : Notes[] on orderId = orderId` )
      ( `  association Detail : Details on orderId = orderId` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` )
      ( `  composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `entity Notes as projection on zr_acaptestnote` )
      ( `  key orderId, itemNo, noteNo` )
      ( `entity Details as projection on zr_acaptestdetail` )
      ( `  key orderId` ) ).
  ENDMETHOD.

  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/s` handler = NEW lcl_service( ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_reach DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    TYPES: BEGIN OF ty_case,
             url    TYPE string,
             status TYPE i,
             has    TYPE string,
           END OF ty_case,
           ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    METHODS setup.
    METHODS insert_data.
    METHODS teardown.
    METHODS sorting FOR TESTING.
    METHODS computing FOR TESTING.
    METHODS filtering FOR TESTING.
    METHODS searching FOR TESTING.
    METHODS applying FOR TESTING.
    METHODS searching_paths FOR TESTING.
    METHODS selecting_paths FOR TESTING.
    METHODS casting FOR TESTING.
    METHODS check IMPORTING cases TYPE ty_cases.
ENDCLASS.

CLASS ltc_reach IMPLEMENTATION.
  METHOD setup.
    insert_data( ).
  ENDMETHOD.

  METHOD insert_data.
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    DATA items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    DATA notes TYPE STANDARD TABLE OF zr_acaptestnote WITH EMPTY KEY.
    DATA details TYPE STANDARD TABLE OF zr_acaptestdetail WITH EMPTY KEY.
    zcl_acap_mock=>discard( ).
    " items 2, 1, 0 and notes 1, 2, 0; order 3 has no detail
    orders = VALUE #( ( orderId = `UT_1` customer = `Ada Air` total = 10 ) ( orderId = `UT_2` customer = `Bob` total = 30 createdat = '2026-01-02 03:04:05.6789' )
                      ( orderId = `UT_3` customer = `Cy Air` total = 20 ) ).
    items = VALUE #( ( orderId = `UT_1` itemNo = 1 product = `pen` quantity = 5 price = 2 )
                     ( orderId = `UT_1` itemNo = 2 product = `cap` quantity = 7 price = 3 )
                     ( orderId = `UT_2` itemNo = 1 product = `pen` quantity = 1 price = 4 ) ).
    notes = VALUE #( ( orderId = `UT_1` itemNo = 1 noteNo = 1 noteText = `one` ) ( orderId = `UT_2` itemNo = 1 noteNo = 1 noteText = `two` )
                     ( orderId = `UT_2` itemNo = 1 noteNo = 2 noteText = `three` ) ).
    details = VALUE #( ( orderId = `UT_1` carrier = `Mail` weight = 3 shipon = '20260305' ) ( orderId = `UT_2` carrier = `Boat` weight = 9 ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = items ).
    zcl_acap_mock=>insert( table = `zr_acaptestnote` data = notes ).
    zcl_acap_mock=>insert( table = `zr_acaptestdetail` data = details ).
  ENDMETHOD.

  METHOD teardown.
    CLEAR lcl_service=>search.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

  METHOD check.
    DATA failures TYPE string_table.
    DATA(client) = NEW zcl_axp_test_client( NEW lcl_service( ) ).
    LOOP AT cases INTO DATA(case).
      DATA(answer) = client->get( `/s/` && replace( val = case-url sub = `MINE` with = `startswith(orderId,'UT_')` ) ).
      DATA(short) = replace( val = answer->body sub = `"orderId":"UT_` with = `"` occ = 0 ).
      IF answer->status <> case-status OR find( val = short sub = case-has ) < 0.
        APPEND |{ case-url } -> { answer->status } { short }| TO failures.
      ENDIF.
      IF answer->status >= 400.
        " an error rolls the test data back
        insert_data( ).
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( concat_lines_of( table = failures sep = ` ### ` ) ).
  ENDMETHOD.

  METHOD sorting.
    check( VALUE #(
      ( url = `Orders?$filter=MINE&$select=orderId&$orderby=Items/$count` status = 200 has = `[{"3"},{"2"},{"1"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$orderby=Notes/$count desc` status = 200 has = `[{"2"},{"1"},{"3"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$orderby=Items/$count($filter=product eq 'pen') desc,total desc` status = 200 has = `[{"2"},{"1"},{"3"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$orderby=Items/$count sub Notes/$count desc,orderId` status = 200 has = `[{"1"},{"3"},{"2"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$orderby=tolower(customer) desc` status = 200 has = `[{"3"},{"2"},{"1"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$orderby=total mul -1&$top=2&$count=true` status = 200 has = `"@odata.count":3,"value":[{"2"},{"3"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId,twice&$compute=total mul 2 as twice&$orderby=twice sub 25 desc` status = 200
        has = `[{"2","twice":60},{"3","twice":40},{"1","twice":20}]` )
      ( url = `Items?$filter=MINE&$select=orderId,itemNo&$orderby=Order/Notes/$count,Order/customer,quantity mul price desc` status = 200
        has = `[{"1","itemNo":"0002"},{"1","itemNo":"0001"},{"2","itemNo":"0001"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$expand=Items($select=itemNo;$orderby=quantity mul -1;$top=1)&$top=1` status = 200
        has = `"Items":[{"itemNo":"0002"}]` )
      ( url = `Orders?$orderby=Nope/$count` status = 400 has = `no collection Nope` )
      ( url = `Orders?$orderby=nope mul 2` status = 400 has = `$orderby: ` ) ) ).
  ENDMETHOD.

  METHOD computing.
    check( VALUE #(
      ( url = `Orders?$filter=MINE&$select=orderId,by,n&$compute=Detail/carrier as by,Items/$count as n` status = 200
        has = `[{"1","by":"Mail","n":2},{"2","by":"Boat","n":1},{"3","by":null,"n":0}]` )
      ( url = `Orders('UT_1')?$select=orderId,w&$compute=Detail/weight add 1 as w` status = 200 has = `"1","w":4` )
      ( url = `Orders?$filter=MINE and n ge 1&$select=orderId,n&$compute=Items/$count as n` status = 200 has = `[{"1","n":2},{"2","n":1}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$expand=Items($select=who;$compute=Order/customer as who;$filter=itemNo eq '0001')&$top=1` status = 200
        has = `"who":"Ada Air"` )
      " without $select the added columns stay inside
      ( url = `Orders?$filter=orderId eq 'UT_2'&$orderby=Items/$count` status = 200 has = `"changedby":""}]}` )
      ( url = `Orders?$compute=Items/product as x` status = 400 has = `only its $count` )
      ( url = `Orders?$compute=Detail/nope as x` status = 400 has = `no property nope` ) ) ).
  ENDMETHOD.

  METHOD filtering.
    check( VALUE #(
      ( url = `Orders?$filter=MINE and $it/total gt 25&$select=orderId&$count=true` status = 200 has = `"@odata.count":1,"value":[{"2"}]` )
      ( url = `Orders/$count?$filter=startswith($it/orderId,'UT_') and $it/customer eq 'Bob'` status = 200 has = `1` )
      ( url = `Orders?$filter=MINE and Items/$count gt Notes/$count&$select=orderId` status = 200 has = `[{"1"}]` )
      ( url = `Orders?$filter=MINE and Items/$count add Notes/$count eq 3&$select=orderId&$count=true` status = 200 has = `"@odata.count":2,"value":[{"1"},{"2"}]` )
      ( url = `Orders/$count?$filter=MINE and Items/$count lt Notes/$count` status = 200 has = `1` )
      ( url = `Orders?$filter=MINE and Items/$count mul 2 gt 3 and Items/any(i: i/quantity gt 6)&$select=orderId` status = 200 has = `[{"1"}]` )
      ( url = `Items?$filter=MINE and Order/Items/$count gt Notes/$count&$select=orderId,itemNo` status = 200
        has = `[{"1","itemNo":"0001"},{"1","itemNo":"0002"}]` ) ) ).
  ENDMETHOD.

  METHOD searching.
    check( VALUE #(
      ( url = `Orders?$filter=MINE&$select=orderId&$search=air` status = 200 has = `[{"1"},{"3"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$search=c*air` status = 200 has = `[{"3"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$expand=Items($select=itemNo;$search=pen;$count=true)&$top=1` status = 200
        has = `"Items@odata.count":1,"Items":[{"itemNo":"0001"}]` )
      ( url = `Items?$apply=filter(MINE)/groupby((product),aggregate(quantity with sum as q))&$search=ca` status = 200 has = `"value":[{"product":"cap","q":7}]` )
      ( url = `Items?$apply=filter(MINE)/groupby((product))/search(pe)` status = 200 has = `"value":[{"product":"pen"}]` )
      ( url = `Items?$apply=filter(MINE)&$search=cap&$select=itemNo` status = 200 has = `"value":[{"itemNo":"0002"}]` ) ) ).
  ENDMETHOD.

  METHOD applying.
    check( VALUE #(
      ( url = `Orders?$filter=MINE&$select=orderId&$expand=Items($apply=aggregate(quantity with sum as q))` status = 200
        has = `[{"1","Items":[{"q":12}]},{"2","Items":[{"q":1}]},{"3","Items":[]}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$expand=Items($apply=groupby((product),aggregate($count as n));$orderby=product;$count=true)` status = 200
        has = `{"1","Items@odata.count":2,"Items":[{"product":"cap","n":1},{"product":"pen","n":1}]},{"2","Items@odata.count":1,"Items":[{"product":"pen","n":1}]}` )
      ( url = `Orders?$filter=MINE&$select=orderId&$expand=Items($apply=topcount(1,quantity);$select=product)` status = 200
        has = `[{"1","Items":[{"product":"cap"}]},{"2","Items":[{"product":"pen"}]},{"3","Items":[]}]` )
      ( url = `Items?$filter=orderId eq 'UT_1'&$select=itemNo&$expand=Notes($apply=aggregate($count as n))` status = 200
        has = `[{"itemNo":"0001","Notes":[{"n":1}]},{"itemNo":"0002","Notes":[]}]` )
      ( url = `Orders?$apply=filter(MINE)/aggregate(Items/$count as n)` status = 200 has = `"value":[{"n":3}]` )
      ( url = `Orders?$apply=filter(MINE and Items/$count gt Notes/$count)/aggregate($count as n)` status = 200 has = `"value":[{"n":1}]` )
      ( url = `Orders?$apply=filter(MINE)/compute(Detail/weight mul 2 as w)/aggregate(w with sum as s)` status = 200 has = `"value":[{"s":24}]` )
      ( url = `Orders?$expand=Detail($apply=identity)` status = 400 has = `belongs to a collection` ) ) ).
  ENDMETHOD.

  METHOD searching_paths.
    lcl_service=>search = `@cds.search: { customer, Detail, Items.product, Items.Notes }`.
    check( VALUE #(
      ( url = `Orders?$filter=MINE&$select=orderId&$search=air` status = 200 has = `[{"1"},{"3"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$search=boat` status = 200 has = `[{"2"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$search=b*t` status = 200 has = `[{"2"}]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$search="b*t"` status = 200 has = `"value":[]` )
      ( url = `Orders?$filter=MINE&$select=orderId&$search=PEN NOT ada&$count=true` status = 200 has = `"@odata.count":1,"value":[{"2"}]` )
      ( url = `Orders?$filter=MINE and total lt 25&$select=orderId&$search=three OR cap OR cy` status = 200 has = `[{"1"},{"3"}]` )
      ( url = `Orders/$count?$filter=MINE&$search=three` status = 200 has = `1` )
      ( url = `Orders?$filter=MINE&$select=orderId&$search=o'x` status = 200 has = `"value":[]` )
      ( url = `Orders?$apply=filter(MINE)/search(pen)/aggregate(total with sum as t)` status = 200 has = `"value":[{"t":40` )
      ( url = `Items?$filter=MINE&$select=itemNo&$expand=Order($select=orderId)&$search=cap` status = 200 has = `[{"itemNo":"0002"` ) ) ).
    lcl_service=>search = `@cds.search: { Detail.nope }`.
    check( VALUE #( ( url = `Orders` status = 500 has = `Detail/nope leads to no text field` ) ) ).
  ENDMETHOD.

  METHOD selecting_paths.
    check( VALUE #(
      ( url = `Orders?$filter=MINE&$select=orderId,Detail/carrier,Items/itemNo&$top=1` status = 200
        has = `$metadata#Orders(orderId,Detail(carrier),Items(itemNo))","value":[{"1","Detail":{"carrier":"Mail"},"Items":[{"itemNo":"0001"},{"itemNo":"0002"}]}` )
      ( url = `Orders('UT_1')?$select=orderId,Items/itemNo,Items/Notes/notetext` status = 200 has = `"Items":[{"itemNo":"0001","Notes":[{"notetext":"one"}]}` )
      ( url = `Orders('UT_1')?$select=Items/itemNo&$expand=Items` status = 400 has = `write $expand=Items($select=itemNo)` )
      ( url = `Orders?$select=Nope/name` status = 400 has = `no navigation property Nope` )
      ( url = `Orders('UT_1')?$select=orderId&$expand=*` status = 200 has = `"Detail":{` ) ) ).
  ENDMETHOD.

  METHOD casting.
    check( VALUE #(
      ( url = `Details?$filter=MINE&$select=orderId,t&$compute=cast(shipon,Edm.String) as t&$top=1` status = 200 has = `"t":"2026-03-05"` )
      ( url = `Details?$filter=MINE and startswith(cast(shipon,Edm.String),'2026-03')&$select=orderId` status = 200 has = `[{"1"}]` )
      ( url = `Items?$filter=MINE and cast(quantity,Edm.String) eq '7'&$select=itemNo` status = 200 has = `[{"itemNo":"0002"}]` )
      ( url = `Items?$filter=MINE and startswith(cast(price,Edm.String),'4')&$select=orderId` status = 200 has = `[{"2"}]` )
      ( url = `Orders?$filter=MINE and startswith(cast(createdat,Edm.String),'2026-01-02T03:04:05')&$select=orderId` status = 200 has = `[{"2"}]` ) ) ).
  ENDMETHOD.
ENDCLASS.
