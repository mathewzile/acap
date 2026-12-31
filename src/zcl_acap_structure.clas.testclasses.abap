" actions and functions with lists, structures and entities
CLASS lcl_service DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    INTERFACES zif_acap_handler.
    METHODS zif_acap_service~define REDEFINITION.
    METHODS constructor.
ENDCLASS.

CLASS lcl_service IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service Shop` )
      ( `type Position {` )
      ( `  product  : String(10);` )
      ( `  quantity : Integer;` )
      ( `  tags     : many String` )
      ( `}` )
      ( `type Receipt { itemCount : Integer; amount : Decimal(9,2); shipOn : Date; positions : Position[]; paid : Boolean }` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `action Submit ( positions : Position[] @mandatory, note : String(5) ) returns Receipt` )
      ( `action Copy ( draft : Orders ) returns Orders` )
      ( `action Sums ( numbers : array of Integer ) returns Integer[]` )
      ( `function Total ( numbers : Integer[], first : Position ) returns Receipt[]` ) ).
  ENDMETHOD.

  METHOD constructor.
    super->constructor( ).
    LOOP AT VALUE string_table( ( `SUBMIT` ) ( `COPY` ) ( `SUMS` ) ( `TOTAL` ) ) INTO DATA(event).
      register( phase = zif_acap_handler=>phase-on entity = `` event = event handler = me ).
    ENDLOOP.
  ENDMETHOD.

  METHOD zif_acap_handler~handle.
    TYPES: BEGIN OF ty_position,
             product  TYPE c LENGTH 10,
             quantity TYPE i,
             tags     TYPE string_table,
           END OF ty_position,
           ty_positions TYPE STANDARD TABLE OF ty_position WITH EMPTY KEY,
           BEGIN OF ty_receipt,
             item_count TYPE i,
             amount     TYPE p LENGTH 5 DECIMALS 2,
             ship_on    TYPE d,
             positions  TYPE ty_positions,
           END OF ty_receipt.
    DATA positions TYPE ty_positions.
    DATA numbers TYPE STANDARD TABLE OF i WITH EMPTY KEY.
    CASE context->event.
      WHEN `SUBMIT`.
        context->param_data( EXPORTING name = `positions` IMPORTING data = positions ).
        context->set_result_data( VALUE ty_receipt( item_count = lines( positions ) amount = '12.5' ship_on = '20261231' positions = positions ) ).
      WHEN `COPY`.
        DATA order TYPE zr_acaptestorder.
        context->param_data( EXPORTING name = `draft` IMPORTING data = order ).
        order-orderid = 'UT_COPY'.
        context->set_result_data( order ).
      WHEN `SUMS`.
        context->param_data( EXPORTING name = `numbers` IMPORTING data = numbers ).
        context->set_result_data( numbers ).
      WHEN `TOTAL`.
        context->param_data( EXPORTING name = `numbers` IMPORTING data = numbers ).
        DATA first TYPE ty_position.
        context->param_data( EXPORTING name = `first` IMPORTING data = first ).
        context->set_result_data( VALUE string_table( ) ).
        DATA receipts TYPE STANDARD TABLE OF ty_receipt WITH EMPTY KEY.
        receipts = VALUE #( ( item_count = REDUCE #( INIT sum = 0 FOR n IN numbers NEXT sum = sum + n ) positions = VALUE #( ( first ) ) ) ).
        context->set_result_data( receipts ).
    ENDCASE.
  ENDMETHOD.

  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/s` handler = NEW lcl_service( ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_structure DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS calls FOR TESTING.
    METHODS metadata FOR TESTING.
ENDCLASS.

CLASS ltc_structure IMPLEMENTATION.
  METHOD calls.
    TYPES: BEGIN OF ty_case,
             url    TYPE string,
             body   TYPE string,
             status TYPE i,
             has    TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    DATA failures TYPE string_table.
    DATA(client) = NEW zcl_axp_test_client( NEW lcl_service( ) ).
    LOOP AT VALUE ty_cases(
        ( url = `Submit` body = `{"positions":[{"product":"pen","quantity":2,"tags":["a","b"]},{"product":"cap"}]}` status = 200
          has = `{"@odata.context":"$metadata#Shop.Receipt","itemCount":2,"amount":12.5,"shipOn":"2026-12-31","positions":[`
             && `{"product":"pen","quantity":2,"tags":["a","b"]},{"product":"cap","quantity":0,"tags":[]}],"paid":null}` )
        ( url = `Submit` body = `{"positions":[],"note":"short"}` status = 200 has = `"itemCount":0` )
        ( url = `Submit` body = `{}` status = 400 has = `"message":"positions is required","target":"positions"` )
        ( url = `Submit` body = `{"positions":{"product":"pen"}}` status = 400 has = `positions must be an array` )
        ( url = `Submit` body = `{"positions":[{"product":"pen","quantity":"x"}]}` status = 400 has = `"target":"positions/0/quantity"` )
        ( url = `Submit` body = `{"positions":[{"product":"pen","colour":"red"}]}` status = 400 has = `Position has no property colour` )
        ( url = `Submit` body = `{"positions":[{"product":"longer than ten"}]}` status = 400 has = `longer than 10` )
        ( url = `Submit` body = `{"positions":[],"note":"too long"}` status = 400 has = `longer than 5` )
        ( url = `Copy` body = `{"draft":{"orderId":"A","customer":"Ada","total":3.5}}` status = 200
          has = `{"@odata.context":"$metadata#Orders/$entity","orderId":"UT_COPY","customer":"Ada","total":3.5` )
        ( url = `Sums` body = `{"numbers":[1,2]}` status = 200 has = `{"@odata.context":"$metadata#Collection(Edm.Int32)","value":[1,2]}` )
        ( url = `Sums` body = `{"numbers":[1,"b"]}` status = 400 has = `numbers/1` )
        " functions get lists and structures as JSON, mostly through an alias
        ( url = `Total(numbers=@n,first=@f)?@n=[1,2,3]&@f=%7B%22product%22:%22a+b%22%7D` status = 200
          has = `{"@odata.context":"$metadata#Collection(Shop.Receipt)","value":[{"itemCount":6,"amount":0,"shipOn":null,"positions":[{"product":"a b"` )
        ( url = `Total(numbers=[4])` status = 200 has = `"itemCount":4` )
        ( url = `Total(numbers=4)` status = 400 has = `must be JSON` )
        ( url = `Orders(@k)?@k='UT_NONE'` status = 404 has = `UT_NONE` )
        ( url = `Orders?$top=1&$filter=customer eq @p and orderId eq '@p'&@p='x'&$count=true` status = 200 has = `"@odata.count":0` ) ) INTO DATA(case).
      DATA(answer) = COND #( WHEN case-body IS INITIAL THEN client->get( `/s/` && case-url )
                             ELSE client->request( method = `POST` url = `/s/` && case-url body = case-body
                                                   headers = VALUE #( ( name = `content-type` value = `application/json` ) ) ) ).
      IF answer->status <> case-status OR find( val = answer->body sub = case-has ) < 0.
        APPEND |{ case-url } { case-body } -> { answer->status } { answer->body }| TO failures.
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( concat_lines_of( table = failures sep = ` ### ` ) ).
  ENDMETHOD.


  METHOD metadata.
    DATA(client) = NEW zcl_axp_test_client( NEW lcl_service( ) ).
    DATA(xml) = client->get( `/s/$metadata` )->body.
    LOOP AT VALUE string_table(
        ( `<ComplexType Name="Position"><Property Name="product" Type="Edm.String" MaxLength="10"/><Property Name="quantity" Type="Edm.Int32"/><Property Name="tags" Type="Collection(Edm.String)"/></ComplexType>` )
        ( `<Property Name="amount" Type="Edm.Decimal" Precision="9" Scale="2"/>` )
        ( `<Parameter Name="positions" Type="Collection(Shop.Position)"/>` )
        ( `<ReturnType Type="Shop.Receipt"/>` ) ( `<ReturnType Type="Collection(Shop.Receipt)"/>` ) ) INTO DATA(part).
      cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = xml sub = part ) >= 0 ) msg = part ).
    ENDLOOP.
    DATA(json) = client->get( `/s/$metadata?$format=json` )->body.
    LOOP AT VALUE string_table(
        ( `"Position":{"$Kind":"ComplexType","product":{"$Type":"Edm.String","$MaxLength":10},` )
        ( `{"$Name":"positions","$Type":"Shop.Position","$Collection":true}` ) ) INTO part.
      cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = json sub = part ) >= 0 ) msg = part ).
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
