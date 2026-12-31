CLASS lcl_plain DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_plain IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service S` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  customer @assert: (case when customer = 'Zoe''s' then 'Not ''Zoe''' when customer = $user then 'Not yourself' end)` )
      ( `  total    @assert: (case` )
      ( `                       when total is null then 'Enter a total'  // 0 is empty too` )
      ( `                       when exists Items[quantity > 5 and (Order.customer = 'Ann' or price between 1 and 2.5)]` )
      ( `                            and total < 100 then 'Too low for ' || customer` )
      ( `                       when exists Items.Notes[noteText like 'stop%'] then 'Stopped'` )
      ( `                     end)` )
      ( `  createdBy @assert: (case when not exists Items and total > 500 then 'No items' end)` )
      ( `  changedAt` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `  association Code  : Codes on customer = codeId` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` )
      ( `  product  @assert: (case when Code.text = 'old' then 'An old product' when product is null then 'Which product?' end)` )
      ( `  quantity @assert: (case when quantity > Order.total and Order.total > 0 then 'More than the order allows' end)` )
      ( `  composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `  association Code  : Codes on product = codeId` )
      ( `entity Notes as projection on zr_acaptestnote` )
      ( `  key orderId, itemNo, noteNo` )
      ( `  noteText @assert: (case when noteText = 'bad' then 'Bad note' end)` )
      ( `entity Codes as projection on zr_acaptestcode` )
      ( `  key codeId` )
      " the literals of a case expression are the same for calculated fields
      ( `entity Types as projection on zr_acaptesttypes { *,` )
      ( `  case when born is null then 'none' when born < date'2026-01-01' then 'old' else 'new' end as age,` )
      ( `  case when stamp > '2020-06-01T00:00:00Z' then 'late' else 'early' end as since }` )
      ( `  key id` )
      ( `  born     @assert: (case when born > date'2026-06-30' then 'Too late' when born < date($now) and countI = 7 then 'Past' end)` )
      ( `  stamp    @assert: (case when stamp < '2020-01-01T00:00:00Z' then 'Too early' when stamp is null and countI = 3 then 'When?' end)` )
      ( `  alarm    @assert: (case when born is null and countI = 1 then 'No date' when born is not null and countI = 2 then 'A date' end)` )
      ( `  name     @assert: (case countI when 11 then 'Eleven' when 12 then null end)` ) ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_drafts DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_drafts IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service S` )
      ( `@odata.draft.enabled` )
      ( `@odata.draft.table: zacap_tst_ord_d` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  customer  @assert: (case when customer is null then 'Who?' end)` )
      ( `  total     @assert: (case when exists Items[quantity > 5] and total < 100 then 'Too low' end)` )
      ( `  changedAt @cds.on.insert: $now @cds.on.update: $now @odata.etag` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `@odata.draft.table: zacap_tst_item_d` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` )
      ( `  product   @assert: (case when Order.customer = 'Bob' and product = 'Pen' then 'No pens for Bob' end)` )
      ( `  association Order : Orders on orderId = orderId` ) ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_app DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    INTERFACES zif_axp_transaction.
ENDCLASS.

CLASS lcl_app IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/s` handler = NEW lcl_plain( ) ).
    app->subtree( path = `/d` handler = NEW lcl_drafts( ) ).
  ENDMETHOD.
  METHOD zif_axp_transaction~rollback.
    RETURN.
  ENDMETHOD.
ENDCLASS.


CLASS ltc_assert DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    CONSTANTS draft TYPE string VALUE `/d/Orders(orderId='UT_1',IsActiveEntity=false)`.
    CONSTANTS active TYPE string VALUE `/d/Orders(orderId='UT_1',IsActiveEntity=true)`.
    TYPES:
      BEGIN OF ty_case,
        method TYPE string,
        url    TYPE string,
        body   TYPE string,
        status TYPE i,
        has    TYPE string,
      END OF ty_case,
      ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    METHODS teardown.
    METHODS insert_data.
    METHODS writes FOR TESTING.
    METHODS many_rows FOR TESTING.
    METHODS draft_messages FOR TESTING.
    METHODS draft_activation FOR TESTING.
    METHODS wrong_declarations FOR TESTING.
    METHODS call
      IMPORTING method        TYPE string DEFAULT `POST`
                url           TYPE string
                body          TYPE string DEFAULT `{}`
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.
    METHODS has
      IMPORTING text TYPE string
                part TYPE string.
ENDCLASS.


CLASS ltc_assert IMPLEMENTATION.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.


  METHOD insert_data.
    INSERT zr_acaptestcode FROM TABLE @( VALUE #( ( codeid = 'Old' text = 'old' ) ( codeid = 'Pen' text = 'new' ) ) ).
    INSERT zr_acaptestorder FROM TABLE @( VALUE #( ( orderid = 'UT_1' customer = 'Ann' total = 200 ) ( orderid = 'UT_2' customer = 'Bob' total = 200 ) ) ).
    INSERT zr_acaptestitem FROM TABLE @( VALUE #( ( orderid = 'UT_1' itemno = '0001' product = 'Pen' quantity = 9 price = 9 )
                                                  ( orderid = 'UT_2' itemno = '0001' product = 'Pen' quantity = 9 price = 9 ) ) ).
  ENDMETHOD.


  METHOD call.
    DATA(app) = NEW lcl_app( ).
    result = NEW zcl_axp_test_client( app_setup = app transaction = app )->request(
      method = method url = url body = COND #( WHEN method = `GET` OR method = `DELETE` THEN `` ELSE body )
      headers = VALUE #( ( name = `content-type` value = `application/json` ) ( name = `if-match` value = `*` ) ) ).
  ENDMETHOD.


  METHOD has.
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = text sub = part ) >= 0 ) msg = |{ part } not in { text }| ).
  ENDMETHOD.


  METHOD writes.
    DATA failures TYPE string_table.
    DATA(user) = |{ cl_abap_context_info=>get_user_technical_name( ) }|.
    LOOP AT VALUE ty_cases(
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_3","customer":"Bob","total":1}` status = 201 has = `UT_3` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_3","customer":"Bob"}` status = 400 has = `"code":"ASSERTION_FAILED","message":"Enter a total","target":"total"` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_3","customer":"Zoe's","total":1}` status = 400 has = `"message":"Not 'Zoe'","target":"customer"` )
        ( method = `POST` url = `Orders` body = |\{"orderId":"UT_3","customer":"{ user }","total":1\}| status = 400 has = `Not yourself` )
        " two of one entity
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_3","customer":"Zoe's"}` status = 400 has = `"message":"2 errors"` )
        " exists: with a path back to the parent, not for another customer
        ( method = `PATCH` url = `Orders('UT_1')` body = `{"total":50}` status = 400 has = `"message":"Too low for Ann","target":"total"` )
        ( method = `PATCH` url = `Orders('UT_2')` body = `{"total":50}` status = 200 has = `UT_2` )
        ( method = `PUT` url = `Orders('UT_1')/total` body = `{"value":50}` status = 400 has = `Too low for Ann` )
        ( method = `PATCH` url = `Orders('UT_1')` body = `{"total":501,"Items":[]}` status = 400 has = `"message":"No items"` )
        ( method = `PATCH` url = `Orders('UT_1')` body = `{"total":501}` status = 200 has = `UT_1` )
        " the check of a row is of what the whole request leaves behind
        ( method = `PATCH` url = `Orders('UT_1')` body = `{"total":50,"Items@delta":[{"itemNo":"0001","quantity":1}]}` status = 200 has = `UT_1` )
        " children: seen from the entity of the request
        ( method = `PATCH` url = `Orders('UT_1')` body = `{"Items@delta":[{"itemNo":"0002","product":"Old"}]}` status = 400
          has = `"message":"An old product","target":"Items(orderId='UT_1',itemNo='0002')/product"` )
        ( method = `POST` url = `Orders('UT_1')/Items` body = `{"itemNo":"0002"}` status = 400 has = `"message":"Which product?","target":"product"` )
        ( method = `POST` url = `Orders('UT_1')/Items` body = `{"itemNo":"0002","product":"Pen","quantity":201}` status = 400 has = `More than the order allows` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_3","customer":"Bob","total":1,"Items":[{"itemNo":"0001","product":"X","Notes":[{"noteNo":"01","noteText":"bad"}]}]}`
          status = 400 has = `"message":"Bad note","target":"Items(orderId='UT_3',itemNo='0001')/Notes(orderId='UT_3',itemNo='0001',noteNo='01')/noteText"` )
        ( method = `POST` url = `Orders` body = `{"orderId":"UT_3","customer":"Bob","total":1,"Items":[{"itemNo":"0001","product":"X","Notes":[{"noteNo":"01","noteText":"stop it"}]}]}`
          status = 400 has = `"message":"Stopped","target":"total"` )
        " a list of changes
        ( method = `PATCH` url = `Orders` body = `{"@context":"#$delta","value":[{"orderId":"UT_2","total":7},{"orderId":"UT_1","total":7}]}` status = 400
          has = `"message":"Too low for Ann","target":"Orders('UT_1')/total"` )
        ( method = `PATCH` url = `Orders` body = `{"@context":"#$delta","value":[{"orderId":"UT_2","total":7},{"orderId":"UT_1","total":700}]}` status = 204 has = `` )
        ( method = `DELETE` url = `Orders('UT_1')` status = 204 has = `` )
        " dates: an empty one is before and after nothing
        ( method = `POST` url = `Types` body = `{"id":"UT"}` status = 201 has = `"age":"none","since":"early"` )
        ( method = `POST` url = `Types` body = `{"id":"UT","counti":7}` status = 201 has = `UT` )
        ( method = `POST` url = `Types` body = `{"id":"UT","born":"2020-01-01","counti":7}` status = 400 has = `Past` )
        ( method = `POST` url = `Types` body = `{"id":"UT","born":"2026-07-01"}` status = 400 has = `Too late` )
        ( method = `POST` url = `Types` body = `{"id":"UT","born":"2026-06-30","stamp":"2021-01-01T00:00:00Z"}` status = 201 has = `"age":"new","since":"late"` )
        ( method = `POST` url = `Types` body = `{"id":"UT","stamp":"2019-01-01T00:00:00Z"}` status = 400 has = `Too early` )
        ( method = `POST` url = `Types` body = `{"id":"UT","counti":3}` status = 400 has = `When?` )
        ( method = `POST` url = `Types` body = `{"id":"UT","counti":1}` status = 400 has = `No date` )
        ( method = `POST` url = `Types` body = `{"id":"UT","counti":2}` status = 201 has = `UT` )
        ( method = `POST` url = `Types` body = `{"id":"UT","born":"2026-01-01","counti":2}` status = 400 has = `A date` )
        ( method = `POST` url = `Types` body = `{"id":"UT","counti":11}` status = 400 has = `Eleven` )
        ( method = `POST` url = `Types` body = `{"id":"UT","counti":12}` status = 201 has = `UT` ) ) INTO DATA(case).
      zcl_acap_mock=>discard( ).
      insert_data( ).
      DATA(answer) = call( method = case-method url = `/s/` && case-url body = case-body ).
      IF answer->status <> case-status OR ( case-has IS NOT INITIAL AND find( val = answer->body sub = case-has ) < 0 ).
        APPEND |{ case-method } { case-url } { case-body } -> { answer->status } { answer->body }| TO failures.
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( concat_lines_of( table = failures sep = ` ### ` ) ).
  ENDMETHOD.


  METHOD many_rows.
    " more than one statement takes, and only the last row is wrong
    INSERT zr_acaptestorder FROM @( VALUE #( orderid = 'UT_1' customer = 'Bob' total = 5 ) ).
    DATA(items) = VALUE string_table( FOR i = 1 UNTIL i > 1100 ( |\{"itemNo":"{ i WIDTH = 4 ALIGN = RIGHT PAD = '0' }","product":"Pen"\}| ) ).
    DATA(body) = |\{"Items":[{ concat_lines_of( table = items sep = `,` ) }]\}|.
    cl_abap_unit_assert=>assert_equals( act = call( method = `PATCH` url = `/s/Orders('UT_1')` body = body )->status exp = 200 ).
    has( text = call( method = `PATCH` url = `/s/Orders('UT_1')` body = replace( val = body sub = `"1100","product":"Pen"` with = `"1100"` ) )->body
         part = `"target":"Items(orderId='UT_1',itemNo='1100')/product"` ).
  ENDMETHOD.


  METHOD draft_messages.
    " nothing is said about a field that was not touched
    DATA(created) = call( url = `/d/Orders` body = `{"orderId":"UT_1"}` )->expect_status( 201 ).
    has( text = created->body part = `"DraftMessages":[]` ).
    has( text = call( method = `PATCH` url = draft body = `{"customer":null}` )->expect_status( 200 )->body part = `"message":"Who?"` ).
    has( text = call( method = `PATCH` url = draft body = `{"customer":"Bob","total":5}` )->body part = `"DraftMessages":[]` ).
    " a change of a child is about its parent too, and the other way round
    call( url = draft && `/Items` body = `{"itemNo":"0001","product":"Pen","quantity":6}` )->expect_status( 201 ).
    DATA(both) = call( method = `GET` url = draft )->body.
    has( text = both part = `"message":"Too low"` ).
    has( text = both part = `"target":"/Orders(orderId='UT_1',IsActiveEntity=false)/total"` ).
    has( text = both part = `"message":"No pens for Bob"` ).
    has( text = both part = `/Items(orderId='UT_1',itemNo='0001',IsActiveEntity=false)/product"` ).
    call( method = `PATCH` url = draft body = `{"customer":"Ann"}` )->expect_status( 200 ).
    DATA(one) = call( method = `GET` url = draft )->body.
    has( text = one part = `"message":"Too low"` ).
    cl_abap_unit_assert=>assert_equals( act = find( val = one sub = `No pens` ) exp = -1 ).
    call( method = `DELETE` url = draft && `/Items(orderId='UT_1',itemNo='0001',IsActiveEntity=false)` )->expect_status( 204 ).
    has( text = call( method = `GET` url = draft )->body part = `"DraftMessages":[]` ).
  ENDMETHOD.


  METHOD draft_activation.
    call( url = `/d/Orders` body = `{"orderId":"UT_1","total":5,"Items":[{"itemNo":"0001","product":"Pen","quantity":6}]}` )->expect_status( 201 ).
    DATA(refused) = call( url = draft && `/S.draftActivate` )->expect_status( 400 ).
    has( text = refused->body part = `"message":"Who?","target":"in/customer"` ).
    has( text = refused->body part = `"message":"Too low","target":"in/total"` ).
    zcl_acap_mock=>discard( ).
    call( url = `/d/Orders` body = `{"orderId":"UT_1","customer":"Bob","total":500,"Items":[{"itemNo":"0001","product":"Pen"}]}` )->expect_status( 201 ).
    has( text = call( url = draft && `/S.draftActivate` )->expect_status( 400 )->body
         part = `"target":"in/Items(orderId='UT_1',itemNo='0001',IsActiveEntity=false)/product"` ).
    zcl_acap_mock=>discard( ).
    call( url = `/d/Orders` body = `{"orderId":"UT_1","customer":"Bob","total":500}` )->expect_status( 201 ).
    call( url = draft && `/S.draftActivate` )->expect_status( 201 ).
    call( method = `PATCH` url = active body = `{"customer":""}` )->expect_status( 400 ).
  ENDMETHOD.


  METHOD wrong_declarations.
    DATA failures TYPE string_table.
    LOOP AT VALUE string_table(
        ( `customer @assert: 'x' # Write once` )
        ( `customer @assert # Write once` )
        ( `customer @assert: (total > 5) # Write: @assert: (case when` )
        ( `customer @assert: (case when total > 5 then 1 end) # messages` )
        ( `customer @assert: (case when total > 5 then 'x') # Expected 'end'` )
        ( `customer @assert: (case when nope = 5 then 'x' end) # nope` )
        ( `customer @assert: (case when total = 'a' then 'x' end) # total` )
        ( `customer @assert: (case when exists Nope then 'x' end) # no association or composition Nope` )
        ( `customer @assert: (case when exists Items[nope = 1] then 'x' end) # nope` )
        ( `customer @assert: (case when Items.quantity > 1 then 'x' end) # leads to many` )
        ( `customer @assert: (case when Nope.x > 1 then 'x' end) # Nope` )
        ( `customer @assert: (case when Order.total > '5' then 'x' end) # Order` )
        ( `customer @assert.nope: 5 # Write once` )
        ( `virtual v : String @assert: (case when total > 5 then 'x' end) # virtual` ) ) INTO DATA(line).
      SPLIT line AT ` # ` INTO DATA(written) DATA(expected).
      TRY.
          zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( VALUE #(
                                   ( `service S` )
                                   ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( written )
                                   ( `composition Items : Items[] on orderId = orderId` )
                                   ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ) )
                                 reader      = zcl_acap_meta_fake=>test_tables( ) ).
          APPEND |{ written }: no error| TO failures.
        CATCH zcx_acap_declaration INTO DATA(error).
          IF find( val = error->message sub = expected ) < 0 OR error->line <> 4.
            APPEND |{ written }: { error->line } { error->message }| TO failures.
          ENDIF.
      ENDTRY.
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( concat_lines_of( table = failures sep = ` ### ` ) ).
  ENDMETHOD.

ENDCLASS.
