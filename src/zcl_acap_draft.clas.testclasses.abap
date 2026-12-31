" notes which handlers run, and changes or refuses rows
CLASS lcl_handler DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_acap_handler.
    DATA said TYPE string_table.
ENDCLASS.

CLASS lcl_handler IMPLEMENTATION.
  METHOD zif_acap_handler~handle.
    FIELD-SYMBOLS <order> TYPE zr_acaptestorder.
    FIELD-SYMBOLS <item> TYPE zr_acaptestitem.
    APPEND |{ context->entity-name } { context->event }| TO said.
    IF context->event = `APPROVE`.
      RETURN.
    ENDIF.
    IF context->entity-name CP `Orders*`.
      " the row type is that of the table entity, for drafts too
      ASSIGN context->data->* TO <order>.
      IF context->entity-name = `Orders` AND <order>-customer = 'BAD'.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `no such customer` target = `customer` ).
      ENDIF.
    ELSEIF context->entity-name = `Items.drafts`.
      ASSIGN context->data->* TO <item>.
      <item>-quantity = 7.
    ENDIF.
  ENDMETHOD.
ENDCLASS.


CLASS lcl_orders DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    METHODS constructor IMPORTING handler TYPE REF TO zif_acap_handler.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_orders IMPLEMENTATION.
  METHOD constructor.
    super->constructor( ).
    register( phase = `before` entity = `Orders.drafts` event = `new` handler = handler ).
    register( phase = `before` entity = `Orders.drafts` event = `patch` handler = handler ).
    register( phase = `before` entity = `Orders.drafts` event = `discard` handler = handler ).
    register( phase = `before` entity = `Orders.drafts` event = `save` handler = handler ).
    register( phase = `after` entity = `Orders.drafts` event = `save` handler = handler ).
    register( phase = `before` entity = `Orders` event = `edit` handler = handler ).
    register( phase = `before` entity = `Orders` event = `save` handler = handler ).
    register( phase = `before` entity = `Items.drafts` event = `new` handler = handler ).
  ENDMETHOD.

  METHOD zif_acap_service~define.
    result = VALUE #( ( `service S` )
                      ( `@odata.draft.enabled` )
                      ( `@odata.draft.table: zacap_tst_ord_d` )
                      ( `entity Orders as projection on zr_acaptestorder { *, Detail.carrier }` )
                      ( `  key orderId` )
                      ( `  customer @mandatory` )
                      ( `  total    @assert.range: [0, 100]` )
                      ( `  createdBy @cds.on.insert: $user` )
                      ( `  changedAt @cds.on.insert: $now @cds.on.update: $now @odata.etag` )
                      ( `  composition Items : Items[] on orderId = orderId` )
                      ( `  composition Detail : Details on orderId = orderId` )
                      ( `@odata.draft.table: zacap_tst_item_d` )
                      ( `entity Items as projection on zr_acaptestitem` )
                      ( `  key orderId, itemNo` )
                      ( `  product @mandatory` )
                      ( `  composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
                      ( `@odata.draft.table: zacap_tst_note_d` )
                      ( `entity Notes as projection on zr_acaptestnote` )
                      ( `  key orderId, itemNo, noteNo` )
                      ( `  noteText` )
                      ( `@odata.draft.table: zacap_tst_detl_d` )
                      ( `entity Details as projection on zr_acaptestdetail` )
                      ( `  key orderId` ) ).
  ENDMETHOD.
ENDCLASS.


" a key from a number range, rows by condition, and an action
CLASS lcl_rules DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    INTERFACES zif_acap_numbers.
    METHODS constructor IMPORTING handler TYPE REF TO zif_acap_handler.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_rules IMPLEMENTATION.
  METHOD constructor.
    super->constructor( ).
    numbers = me.
    register( phase = `on` entity = `Orders` event = `Approve` handler = handler ).
    register( phase = `on` entity = `Orders.drafts` event = `Approve` handler = handler ).
  ENDMETHOD.

  METHOD zif_acap_numbers~next.
    result = `9999999042`.
  ENDMETHOD.

  METHOD zif_acap_service~define.
    result = VALUE #( ( `service R` )
                      ( `@odata.draft.enabled` )
                      ( `@odata.draft.table: zacap_tst_ord_d` )
                      ( `@restrict: [{ grant: ['READ', 'UPDATE'], where: (customer = 'Ann') }, { grant: ['CREATE', 'Approve'] }]` )
                      ( `entity Orders as projection on zr_acaptestorder` )
                      ( `  key orderId @numberrange: ['ANY', '01']` )
                      ( `  customer` )
                      ( `action Approve on Orders () returns Orders` ) ).
  ENDMETHOD.
ENDCLASS.


" orders and details whose keys are drawn when they are saved. The events have their other names here
CLASS lcl_late DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    INTERFACES zif_acap_numbers.
    DATA drawn TYPE i READ-ONLY.
    METHODS constructor IMPORTING handler TYPE REF TO zif_acap_handler.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_late IMPLEMENTATION.
  METHOD constructor.
    super->constructor( ).
    numbers = me.
    register( phase = `before` entity = `Orders.drafts` event = `UPDATE` handler = handler ).
    register( phase = `before` entity = `Orders.drafts` event = `CANCEL` handler = handler ).
    register( phase = `after` entity = `Orders.drafts` event = `SAVE` handler = handler ).
    register( phase = `before` entity = `Orders` event = `CREATE` handler = handler ).
  ENDMETHOD.

  METHOD zif_acap_numbers~next.
    drawn = drawn + 1.
    result = |{ 9999999000 + drawn }|.
  ENDMETHOD.

  METHOD zif_acap_service~define.
    result = VALUE #( ( `service L` )
                      ( `@odata.draft.enabled` )
                      ( `@odata.draft.table: zacap_tst_ord_d` )
                      ( `entity Orders as projection on zr_acaptestorder` )
                      ( `  key orderId @numberrange: ['ANY', '01'] @numberrange.late` )
                      ( `  customer @mandatory` )
                      ( `  composition Items : Items[] on orderId = orderId` )
                      ( `@odata.draft.table: zacap_tst_item_d` )
                      ( `entity Items as projection on zr_acaptestitem` )
                      ( `  key orderId, itemNo` )
                      ( `  product` ) ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_app DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    " a refused request must not take the rows of the test with it
    INTERFACES zif_axp_transaction.
    DATA handler TYPE REF TO lcl_handler.
    DATA late TYPE REF TO lcl_late.
    METHODS constructor.
ENDCLASS.

CLASS lcl_app IMPLEMENTATION.
  METHOD constructor.
    handler = NEW #( ).
    late = NEW #( handler ).
  ENDMETHOD.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/s` handler = NEW lcl_orders( handler ) ).
    app->subtree( path = `/r` handler = NEW lcl_rules( handler ) ).
    app->subtree( path = `/l` handler = late ).
  ENDMETHOD.
  METHOD zif_axp_transaction~rollback.
    RETURN.
  ENDMETHOD.
ENDCLASS.


CLASS ltc_draft DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    TYPES ty_orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    TYPES ty_items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    TYPES ty_notes TYPE STANDARD TABLE OF zr_acaptestnote WITH EMPTY KEY.
    CONSTANTS active TYPE string VALUE `/s/Orders(orderId='UT_1',IsActiveEntity=true)`.
    CONSTANTS draft TYPE string VALUE `/s/Orders(orderId='UT_1',IsActiveEntity=false)`.
    DATA app TYPE REF TO lcl_app.
    METHODS setup.
    METHODS teardown.
    METHODS new_and_activate FOR TESTING.
    METHODS edit_deep_and_activate FOR TESTING.
    METHODS discard FOR TESTING.
    METHODS guards_of_active FOR TESTING.
    METHODS lists_and_filters FOR TESTING.
    METHODS messages FOR TESTING.
    METHODS refused_by_checks FOR TESTING.
    METHODS refused_by_handler FOR TESTING.
    METHODS other_user FOR TESTING.
    METHODS timeout FOR TESTING.
    METHODS old_drafts_go FOR TESTING.
    METHODS events FOR TESTING.
    METHODS wrong_calls FOR TESTING.
    METHODS number_range FOR TESTING.
    METHODS late_number FOR TESTING.
    METHODS restricted FOR TESTING.
    METHODS own_action FOR TESTING.
    METHODS call
      IMPORTING method        TYPE string DEFAULT `POST`
                url           TYPE string
                body          TYPE string DEFAULT `{}`
                match         TYPE string DEFAULT `*`
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.
    METHODS seed.
    METHODS has
      IMPORTING text TYPE string
                part TYPE string.
    METHODS foreign
      IMPORTING age TYPE i.
ENDCLASS.

CLASS ltc_draft IMPLEMENTATION.

  METHOD setup.
    app = NEW #( ).
  ENDMETHOD.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

  METHOD call.
    result = NEW zcl_axp_test_client( app_setup = app transaction = app )->request(
      method = method url = url body = COND #( WHEN method = `GET` OR method = `DELETE` THEN `` ELSE body )
      headers = VALUE #( ( name = `content-type` value = `application/json` )
                         ( LINES OF COND #( WHEN match IS NOT INITIAL AND method <> `GET`
                                            THEN VALUE zif_axp_adapter=>ty_fields( ( name = `if-match` value = match ) ) ) ) ) ).
  ENDMETHOD.

  METHOD has.
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = text sub = part ) >= 0 ) msg = |{ part } not in { text }| ).
  ENDMETHOD.

  METHOD seed.
    zcl_acap_mock=>insert( table = `zr_acaptestorder`
                           data  = VALUE ty_orders( ( orderId = 'UT_1' customer = 'Ann' total = 5 changedAt = utclong_current( ) ) ) ).
  ENDMETHOD.

  METHOD foreign.
    " somebody else edits the order since age seconds
    seed( ).
    DATA(at) = utclong_add( val = utclong_current( ) seconds = - age ).
    INSERT zacap_draft_adm FROM @( VALUE #( draftuuid = 'FF01' root_table = 'ZACAP_TST_ORD_D' created_at = at created_by = 'SOMEONE'
                                            changed_at = at changed_by = 'SOMEONE' in_process_by = 'SOMEONE' ) ).
    INSERT zacap_tst_ord_d FROM @( VALUE #( orderid = 'UT_1' customer = 'Hidden' draftuuid = 'FF01' hasactiveentity = 'X' ) ).
  ENDMETHOD.

  METHOD new_and_activate.
    DATA(created) = call( url = `/s/Orders` body = `{"orderId":"UT_1","Items":[{"itemNo":"0001","product":"Pen"}]}` )->expect_status( 201 ).
    has( text = created->body part = `"IsActiveEntity":false,"HasActiveEntity":false,"HasDraftEntity":false` ).
    SELECT COUNT( * ) FROM zr_acaptestorder WHERE orderid = 'UT_1' INTO @DATA(count).
    cl_abap_unit_assert=>assert_equals( act = count exp = 0 ).
    call( method = `PATCH` url = draft body = `{"customer":"Bob","carrier":"Post"}` )->expect_status( 200 ).
    DATA(done) = call( url = draft && `/S.draftActivate` )->expect_status( 201 ).
    has( text = done->body part = `"IsActiveEntity":true` ).
    SELECT SINGLE customer FROM zr_acaptestorder WHERE orderid = 'UT_1' INTO @DATA(customer).
    cl_abap_unit_assert=>assert_equals( act = customer exp = 'Bob' ).
    SELECT SINGLE quantity FROM zr_acaptestitem WHERE orderid = 'UT_1' INTO @DATA(quantity).
    cl_abap_unit_assert=>assert_equals( act = quantity exp = 7 ).
    SELECT SINGLE carrier FROM zr_acaptestdetail WHERE orderid = 'UT_1' INTO @DATA(carrier).
    cl_abap_unit_assert=>assert_equals( act = carrier exp = 'Post' ).
    " nothing of the draft is left
    SELECT COUNT( * ) FROM zacap_tst_item_d WHERE orderid = 'UT_1' INTO @count.
    cl_abap_unit_assert=>assert_equals( act = count exp = 0 ).
    call( method = `GET` url = draft )->expect_status( 404 ).
  ENDMETHOD.

  METHOD edit_deep_and_activate.
    seed( ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = VALUE ty_items(
      ( orderId = 'UT_1' itemNo = '0001' product = 'Pen' ) ( orderId = 'UT_1' itemNo = '0002' product = 'Ink' ) ( orderId = 'UT_1' itemNo = '0003' product = 'Cap' ) ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestnote` data = VALUE ty_notes(
      ( orderId = 'UT_1' itemNo = '0001' noteNo = '01' noteText = 'a' ) ( orderId = 'UT_1' itemNo = '0002' noteNo = '01' noteText = 'b' ) ) ).
    call( url = active && `/S.draftEdit` )->expect_status( 201 ).
    DATA(item) = |{ draft }/Items(orderId='UT_1',itemNo='0001',IsActiveEntity=false)|.
    call( method = `PATCH` url = |{ item }/Notes(orderId='UT_1',itemNo='0001',noteNo='01',IsActiveEntity=false)| body = `{"noteText":"changed"}` )->expect_status( 200 ).
    call( method = `DELETE` url = |{ draft }/Items(orderId='UT_1',itemNo='0002',IsActiveEntity=false)| )->expect_status( 204 ).
    call( url = draft && `/Items` body = `{"itemNo":"0004","product":"New"}` )->expect_status( 201 ).
    " until then the active entity has all it had
    SELECT COUNT( * ) FROM zr_acaptestitem WHERE orderid = 'UT_1' INTO @DATA(count).
    cl_abap_unit_assert=>assert_equals( act = count exp = 3 ).
    call( url = draft && `/S.draftActivate` )->expect_status( 200 ).
    SELECT itemno FROM zr_acaptestitem WHERE orderid = 'UT_1' ORDER BY itemno INTO TABLE @DATA(items).
    cl_abap_unit_assert=>assert_equals( act = concat_lines_of( table = VALUE string_table( FOR one IN items ( CONV string( one-itemno ) ) ) sep = `,` )
                                        exp = `0001,0003,0004` ).
    SELECT notetext FROM zr_acaptestnote WHERE orderid = 'UT_1' INTO TABLE @DATA(notes).
    cl_abap_unit_assert=>assert_equals( act = lines( notes ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = notes[ 1 ]-notetext exp = 'changed' ).
  ENDMETHOD.

  METHOD discard.
    seed( ).
    call( url = active && `/S.draftEdit` )->expect_status( 201 ).
    call( method = `PATCH` url = draft body = `{"customer":"Bob"}` )->expect_status( 200 ).
    call( method = `DELETE` url = draft )->expect_status( 204 ).
    has( text = call( method = `GET` url = active )->body part = `"customer":"Ann"` ).
    SELECT COUNT( * ) FROM zacap_tst_ord_d WHERE orderid = 'UT_1' INTO @DATA(count).
    cl_abap_unit_assert=>assert_equals( act = count exp = 0 ).
  ENDMETHOD.

  METHOD guards_of_active.
    seed( ).
    " without a draft an active entity is written as ever
    call( method = `PATCH` url = active body = `{"total":6}` )->expect_status( 200 ).
    call( url = active && `/S.draftEdit` )->expect_status( 201 ).
    has( text = call( method = `PATCH` url = active body = `{"total":7}` )->expect_status( 409 )->body part = `DRAFT_ALREADY_EXISTS` ).
    has( text = call( method = `DELETE` url = active )->expect_status( 403 )->body part = `DRAFT_ACTIVE_DELETE_FORBIDDEN_DRAFT_EXISTS` ).
    has( text = call( url = `/s/Items` body = `{"orderId":"UT_1","itemNo":"0001"}` )->expect_status( 422 )->body part = `DRAFT_MODIFICATION_ONLY_VIA_ROOT` ).
  ENDMETHOD.

  METHOD lists_and_filters.
    seed( ).
    call( url = active && `/S.draftEdit` )->expect_status( 201 ).
    call( url = `/s/Orders` body = `{"orderId":"UT_2","customer":"New"}` )->expect_status( 201 ).
    DATA(own) = `/s/Orders/$count?$filter=startswith(orderId,'UT_') and `.
    LOOP AT VALUE string_table( ( `3 orderId ne ''` ) ( `2 IsActiveEntity eq false` ) ( `1 IsActiveEntity eq true` ) ( `0 IsActiveEntity eq true and HasDraftEntity eq false` )
                                ( `2 (IsActiveEntity eq false or SiblingEntity/IsActiveEntity eq null)` ) ( `1 HasActiveEntity eq true` )
                                ( `0 SiblingEntity/IsActiveEntity eq null and DraftAdministrativeData/InProcessByUser eq ''` )
                                ( `3 DraftAdministrativeData/DraftIsCreatedByMe eq true` ) ) INTO DATA(line).
      SPLIT line AT ` ` INTO DATA(number) DATA(filter).
      cl_abap_unit_assert=>assert_equals( act = call( method = `GET` url = own && filter )->expect_status( 200 )->body exp = number msg = filter ).
    ENDLOOP.
    has( text = call( method = `GET` url = active && `?$expand=SiblingEntity($select=IsActiveEntity)` )->body part = `"SiblingEntity":{` ).
  ENDMETHOD.

  METHOD messages.
    call( url = `/s/Orders` body = `{"orderId":"UT_1","customer":"Bob"}` )->expect_status( 201 ).
    " stored although activation would refuse it
    DATA(changed) = call( method = `PATCH` url = draft body = `{"total":101}` )->expect_status( 200 ).
    has( text = changed->body part = `"total":101` ).
    has( text = changed->body part = `"target":"/Orders(orderId='UT_1',IsActiveEntity=false)/total"` ).
    has( text = call( method = `PATCH` url = draft body = `{"total":50}` )->body part = `"DraftMessages":[]` ).
    " a value that is no number cannot be stored
    call( method = `PATCH` url = draft body = `{"total":"x"}` )->expect_status( 400 ).
  ENDMETHOD.

  METHOD refused_by_checks.
    call( url = `/s/Orders` body = `{"orderId":"UT_1","Items":[{"itemNo":"0001"}]}` )->expect_status( 201 ).
    DATA(refused) = call( url = draft && `/S.draftActivate` )->expect_status( 400 ).
    has( text = refused->body part = `"target":"in/customer"` ).
    has( text = refused->body part = `"target":"in/Items(orderId='UT_1',itemNo='0001',IsActiveEntity=false)/product"` ).
    cl_abap_unit_assert=>assert_false( zcl_acap_draft=>has_pending( ) ).
  ENDMETHOD.

  METHOD refused_by_handler.
    call( url = `/s/Orders` body = `{"orderId":"UT_1","customer":"BAD"}` )->expect_status( 201 ).
    DATA(refused) = call( url = draft && `/S.draftActivate` )->expect_status( 400 ).
    has( text = refused->body part = `"message":"no such customer","target":"in/customer"` ).
  ENDMETHOD.

  METHOD other_user.
    foreign( 60 ).
    " not to be seen, only that it is there and whose it is
    call( method = `GET` url = draft )->expect_status( 404 ).
    has( text = call( method = `GET` url = active && `?$select=HasDraftEntity&$expand=DraftAdministrativeData($select=InProcessByUser)` )->body
         part = `"HasDraftEntity":true,"DraftAdministrativeData":{"InProcessByUser":"SOMEONE"}` ).
    call( url = active && `/S.draftEdit` )->expect_status( 409 ).
    has( text = call( method = `PATCH` url = draft body = `{"total":1}` )->expect_status( 403 )->body part = `DRAFT_LOCKED_BY_ANOTHER_USER` ).
    call( method = `DELETE` url = draft )->expect_status( 403 ).
    has( text = call( method = `DELETE` url = active )->expect_status( 403 )->body part = `DRAFT_LOCKED_BY_ANOTHER_USER` ).
    cl_abap_unit_assert=>assert_equals(
      act = call( method = `GET` url = `/s/Orders/$count?$filter=orderId eq 'UT_1' and IsActiveEntity eq true and SiblingEntity/IsActiveEntity eq null and DraftAdministrativeData/InProcessByUser ne ''` )->body
      exp = `1` ).
  ENDMETHOD.

  METHOD timeout.
    foreign( 1000 ).
    has( text = call( method = `GET` url = active && `?$select=orderId&$expand=DraftAdministrativeData($select=InProcessByUser)` )->body part = `"InProcessByUser":""` ).
    " first the user is asked, then the draft of the other one is replaced
    call( url = active && `/S.draftEdit` body = `{"PreserveChanges":true}` )->expect_status( 409 ).
    has( text = call( url = active && `/S.draftEdit` body = `{"PreserveChanges":false}` )->expect_status( 201 )->body part = `"customer":"Ann"` ).
  ENDMETHOD.

  METHOD old_drafts_go.
    foreign( 31 * 86400 ).
    call( url = `/s/Orders` body = `{"orderId":"UT_2"}` )->expect_status( 201 ).
    SELECT COUNT( * ) FROM zacap_tst_ord_d WHERE orderid = 'UT_1' INTO @DATA(count).
    cl_abap_unit_assert=>assert_equals( act = count exp = 0 ).
  ENDMETHOD.

  METHOD events.
    seed( ).
    call( url = active && `/S.draftEdit` )->expect_status( 201 ).
    call( method = `PATCH` url = draft body = `{"customer":"Bob"}` )->expect_status( 200 ).
    call( url = draft && `/Items` body = `{"itemNo":"0001","product":"Pen"}` )->expect_status( 201 ).
    call( url = draft && `/S.draftActivate` )->expect_status( 200 ).
    call( url = `/s/Orders` body = `{"orderId":"UT_2"}` )->expect_status( 201 ).
    call( method = `DELETE` url = `/s/Orders(orderId='UT_2',IsActiveEntity=false)` )->expect_status( 204 ).
    cl_abap_unit_assert=>assert_equals( act = app->handler->said
                                        exp = VALUE string_table( ( `Orders EDIT` ) ( `Orders.drafts PATCH` ) ( `Items.drafts NEW` ) ( `Orders.drafts SAVE` )
                                                                  ( `Orders UPDATE` ) ( `Orders.drafts SAVE` ) ( `Orders.drafts NEW` ) ( `Orders.drafts DISCARD` ) ) ).
  ENDMETHOD.

  METHOD number_range.
    " drawn for the draft, and kept by the active entity
    has( text = call( url = `/r/Orders` body = `{"customer":"Ann"}` )->expect_status( 201 )->body part = `"orderId":"9999999042"` ).
    call( url = `/r/Orders(orderId='9999999042',IsActiveEntity=false)/R.draftActivate` )->expect_status( 201 ).
    SELECT SINGLE customer FROM zr_acaptestorder WHERE orderid = '9999999042' INTO @DATA(customer).
    cl_abap_unit_assert=>assert_equals( act = customer exp = 'Ann' ).
  ENDMETHOD.

  METHOD late_number.
    " a refused draft takes no number; the refusal rolls back, which takes the draft of this test with it
    DATA(refused) = match( val = call( url = `/l/Orders` )->expect_status( 201 )->body pcre = `(?<="orderId":")_[0-9A-Z]{9}(?=")` ).
    call( url = |/l/Orders(orderId='{ refused }',IsActiveEntity=false)/L.draftActivate| )->expect_status( 400 ).
    cl_abap_unit_assert=>assert_equals( act = app->late->drawn exp = 0 ).
    DATA(created) = call( url = `/l/Orders` body = `{"Items":[{"itemNo":"0001","product":"Pen"}]}` )->expect_status( 201 ).
    DATA(key) = match( val = created->body pcre = `(?<="orderId":")_[0-9A-Z]{9}(?=")` ).
    cl_abap_unit_assert=>assert_not_initial( act = key msg = created->body ).
    DATA(new) = |/l/Orders(orderId='{ key }',IsActiveEntity=false)|.
    call( method = `PATCH` url = new body = `{"customer":"Bob"}` )->expect_status( 200 ).
    has( text = call( url = new && `/L.draftActivate` )->expect_status( 201 )->body part = `"orderId":"9999999001"` ).
    cl_abap_unit_assert=>assert_equals( act = app->late->drawn exp = 1 ).
    SELECT SINGLE product FROM zr_acaptestitem WHERE orderid = '9999999001' INTO @DATA(product).
    cl_abap_unit_assert=>assert_equals( act = product exp = 'Pen' ).
    " the number stays when the order is edited
    call( url = `/l/Orders(orderId='9999999001',IsActiveEntity=true)/L.draftEdit` )->expect_status( 201 ).
    call( method = `PATCH` url = `/l/Orders(orderId='9999999001',IsActiveEntity=false)` body = `{"customer":"Cid"}` )->expect_status( 200 ).
    call( url = `/l/Orders(orderId='9999999001',IsActiveEntity=false)/L.draftActivate` )->expect_status( 200 ).
    " without a draft: not before the checks either
    call( url = `/l/Orders` body = `{"IsActiveEntity":true}` )->expect_status( 400 ).
    cl_abap_unit_assert=>assert_equals( act = app->late->drawn exp = 1 ).
    has( text = call( url = `/l/Orders` body = `{"IsActiveEntity":true,"customer":"Dan"}` )->expect_status( 201 )->body part = `"orderId":"9999999002"` ).
    " two drafts at once have different keys; CANCEL and UPDATE are DISCARD and PATCH
    DATA(first) = match( val = call( url = `/l/Orders` )->body pcre = `(?<="orderId":")_[0-9A-Z]{9}(?=")` ).
    DATA(second) = match( val = call( url = `/l/Orders` )->body pcre = `(?<="orderId":")_[0-9A-Z]{9}(?=")` ).
    cl_abap_unit_assert=>assert_true( xsdbool( first < second ) ).
    call( method = `DELETE` url = |/l/Orders(orderId='{ first }',IsActiveEntity=false)| )->expect_status( 204 ).
    cl_abap_unit_assert=>assert_equals( act = app->handler->said
                                        exp = VALUE string_table( ( `Orders.drafts PATCH` ) ( `Orders CREATE` ) ( `Orders.drafts SAVE` )
                                                                  ( `Orders.drafts PATCH` ) ( `Orders.drafts SAVE` )
                                                                  ( `Orders CREATE` ) ( `Orders CREATE` ) ( `Orders.drafts DISCARD` ) ) ).
  ENDMETHOD.

  METHOD restricted.
    seed( ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = VALUE ty_orders( ( orderId = 'UT_2' customer = 'Bob' ) ) ).
    call( method = `GET` url = `/r/Orders('UT_2')` )->expect_status( 404 ).
    DATA(refused) = call( url = `/r/Orders(orderId='UT_2',IsActiveEntity=true)/R.draftEdit` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( refused->status = 403 OR refused->status = 404 ) msg = refused->body ).
    SELECT COUNT( * ) FROM zacap_tst_ord_d WHERE orderid = 'UT_2' INTO @DATA(count).
    cl_abap_unit_assert=>assert_equals( act = count exp = 0 ).
    " the own draft is seen whatever it holds
    call( url = `/r/Orders(orderId='UT_1',IsActiveEntity=true)/R.draftEdit` )->expect_status( 201 ).
    has( text = call( method = `PATCH` url = `/r/Orders(orderId='UT_1',IsActiveEntity=false)` body = `{"customer":"Cid"}` )->expect_status( 200 )->body part = `"Cid"` ).
    call( method = `GET` url = `/r/Orders(orderId='UT_1',IsActiveEntity=false)` )->expect_status( 200 ).
  ENDMETHOD.

  METHOD own_action.
    seed( ).
    call( url = `/r/Orders(orderId='UT_1',IsActiveEntity=true)/R.Approve` )->expect_status( 200 ).
    call( url = `/r/Orders(orderId='UT_1',IsActiveEntity=true)/R.draftEdit` )->expect_status( 201 ).
    has( text = call( url = `/r/Orders(orderId='UT_1',IsActiveEntity=false)/R.Approve` )->expect_status( 200 )->body part = `"IsActiveEntity":false` ).
    cl_abap_unit_assert=>assert_equals( act = app->handler->said exp = VALUE string_table( ( `Orders APPROVE` ) ( `Orders.drafts APPROVE` ) ) ).
  ENDMETHOD.

  METHOD wrong_calls.
    seed( ).
    call( url = active && `/S.draftActivate` )->expect_status( 400 ).
    call( url = draft && `/S.draftEdit` )->expect_status( 400 ).
    call( url = draft && `/S.draftActivate` )->expect_status( 404 ).
    call( url = active && `/S.draftEdit` )->expect_status( 201 ).
    call( url = draft && `/S.draftActivate` match = `` )->expect_status( 428 ).
    call( url = draft && `/S.draftActivate` match = `W/"old"` )->expect_status( 412 ).
    call( url = draft && `/S.draftPrepare` body = `{"SideEffectsQualifier":""}` )->expect_status( 200 ).
  ENDMETHOD.

ENDCLASS.
