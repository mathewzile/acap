CLASS ltd_service DEFINITION FINAL INHERITING FROM zcl_acap_service FOR TESTING.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS ltd_service IMPLEMENTATION.

  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service S` )
      ( `@title: 'Order "A"'` )
      ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ( `createdAt` )
      ( `composition Items : Items[] on orderId = orderId` )
      ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
      ( `@Aggregation.ApplySupported` )
      ( `entity Sales as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
      ( `price @Aggregation.default: #SUM` ) ( `virtual load : Integer` )
      ( `@hierarchy` )
      ( `entity Tree as projection on zr_acaptestorder` ) ( `key orderId` )
      ( `association Parent : Tree on customer = orderId` )
      ( `@Aggregation.ApplySupported @UI.Chart: { ChartType: #Bar, Dimensions: [product], Measures: [price] }` )
      ( `entity Charted as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ( `price @Aggregation.default: #SUM` )
      ( `@UI: { LineItem: [{Value: total}], SelectionFields: [customer], FieldGroup #General: {Data: [{Value: total}]}, HeaderInfo.TypeName: 'Own' }` )
      ( `entity Own as projection on zr_acaptestorder` ) ( `key orderId` )
      ( `@odata.singleton` )
      ( `entity First as projection on zr_acaptestorder` ) ( `key orderId` ) ).
  ENDMETHOD.

ENDCLASS.


CLASS ltd_app DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    METHODS constructor
      IMPORTING systems TYPE string_table OPTIONAL.
  PRIVATE SECTION.
    DATA systems TYPE string_table.
ENDCLASS.

CLASS ltd_app IMPLEMENTATION.

  METHOD constructor.
    me->systems = COND #( WHEN systems IS SUPPLIED THEN systems ELSE VALUE #( ( `OTHER` ) ( |{ sy-sysid }| ) ) ).
  ENDMETHOD.


  METHOD zif_axp_app_setup~setup.
    app->subtree( path    = `/preview`
                  handler = NEW zcl_acap_preview( systems = systems )->add( path = `/s` service = NEW ltd_service( ) ) ).
  ENDMETHOD.

ENDCLASS.


"! The only service of an HTTP service, mounted at its root
CLASS ltd_root_app DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.

CLASS ltd_root_app IMPLEMENTATION.

  METHOD zif_axp_app_setup~setup.
    DATA(service) = NEW ltd_service( ).
    app->subtree( path    = `/preview`
                  handler = NEW zcl_acap_preview( systems = VALUE #( ( |{ sy-sysid }| ) ) )->add( path = `/` service = service ) ).
    app->subtree( path = `/` handler = service ).
  ENDMETHOD.

ENDCLASS.


CLASS ltc_preview DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS index_lists_entity_sets FOR TESTING.
    METHODS table_types FOR TESTING RAISING cx_static_check.
    METHODS columns FOR TESTING.
    METHODS page_escapes FOR TESTING RAISING cx_static_check.
    METHODS refused FOR TESTING.
    METHODS only_on_listed_systems FOR TESTING.
    METHODS service_at_the_root FOR TESTING.
    METHODS body
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS has
      IMPORTING text TYPE string
                part TYPE string.
ENDCLASS.

CLASS ltc_preview IMPLEMENTATION.

  METHOD body.
    result = NEW zcl_axp_test_client( NEW ltd_app( ) )->get( `/preview` && path )->expect_status( 200 )->body.
  ENDMETHOD.


  METHOD has.
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = text sub = part ) >= 0 ) msg = |Missing: { part } in { text }| ).
  ENDMETHOD.


  METHOD index_lists_entity_sets.
    DATA(html) = body( `` ).
    has( text = html part = `/preview/s/Orders/flp.html"><svg class="list"` ).
    has( text = html part = `<strong>Orders</strong><em>Order "A"</em><span>Table</span>` ).
    has( text = html part = `<strong>Sales</strong><span>Analytical table</span>` ).
    has( text = html part = `<strong>Charted</strong><span>Chart and analytical table</span>` ).
    has( text = html part = `<strong>Tree</strong><span>Tree table</span>` ).
    has( text = html part = `/s/$metadata">` ).
    " a list report cannot show a singleton
    cl_abap_unit_assert=>assert_false( xsdbool( html CS `/First/` ) ).
  ENDMETHOD.


  METHOD table_types.
    DATA(orders) = body( `/s/Orders/manifest.json` ).
    zcl_axp_json_tree=>parse( orders ).
    cl_abap_unit_assert=>assert_false( xsdbool( orders CS `tableSettings` ) ).
    has( text = orders part = `"pattern":"Orders({OrdersKey})/Items({Orders_ItemsKey}):?query:"` ).
    has( text = orders part = `"contextPath":"/Orders/Items"` ).
    DATA(sales) = body( `/s/Sales/manifest.json` ).
    zcl_axp_json_tree=>parse( sales ).
    has( text = sales part = `{"@com.sap.vocabularies.UI.v1.LineItem":{"tableSettings":{"type":"AnalyticalTable"}}}` ).
    cl_abap_unit_assert=>assert_false( xsdbool( sales CS `"views"` ) ).
    DATA(charted) = body( `/s/Charted/manifest.json` ).
    zcl_axp_json_tree=>parse( charted ).
    has( text = charted part = `"defaultPath":"both"` ).
    has( text = body( `/s/Tree/manifest.json` ) part = `{"type":"TreeTable","hierarchyQualifier":"TreeHierarchy"}` ).
  ENDMETHOD.


  METHOD columns.
    DATA(xml) = body( `/s/Orders/annotation.xml` ).
    has( text = xml part = `<PropertyValue Property="TypeName" String="Order &quot;A&quot;"/>` ).
    has( text = xml part = `AnnotationPath="Items/@UI.LineItem"` ).
    " the link to the order is the same in all rows of its items
    has( text = xml part = `<Annotation Term="UI.LineItem"><Collection><Record Type="UI.DataField"><PropertyValue Property="Value" Path="itemNo"/>` ).
    " an analytical table has no virtual columns, and starts with the totals
    DATA(sales) = body( `/s/Sales/annotation.xml` ).
    has( text = sales part = `<PropertyValue Property="Total"><Collection><PropertyPath>price</PropertyPath></Collection></PropertyValue>` ).
    cl_abap_unit_assert=>assert_false( xsdbool( substring_before( val = sales sub = `UI.FieldGroup` ) CS `"load"` ) ).
    " what the declaration has is not generated, the rest is
    DATA(own) = body( `/s/Own/annotation.xml` ).
    has( text = own part = `<Annotations Target="SAP.Own"><Annotation Term="UI.Facets">` ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = count( val = own sub = `<Annotation ` ) ).
  ENDMETHOD.


  METHOD page_escapes.
    DATA(html) = body( `/s/Orders/flp.html` ).
    has( text = html part = `src="/sap/public/bc/ui5_ui5/1/resources/sap-ui-cachebuster/sap/ushell/bootstrap/cdm.js"` ).
    has( text = html part = `content="{&quot;defaultRenderer&quot;:&quot;fiori2&quot;` ).
    " a title with quotes
    zcl_axp_json_tree=>parse( body( `/s/Orders/cdm.json` ) ).
    has( text = body( `/s/Orders/Component.js` ) part = `Component.extend("acap.preview.S.Orders.Component"` ).
  ENDMETHOD.


  METHOD only_on_listed_systems.
    LOOP AT VALUE string_table( ( `` ) ( `/s/Orders` ) ( `/s/Orders/flp.html` ) ( `/s/Orders/annotation.xml` ) ) INTO DATA(path).
      NEW zcl_axp_test_client( NEW ltd_app( VALUE #( ( `OTHER` ) ) ) )->get( `/preview` && path )->expect_status( 404 ).
      NEW zcl_axp_test_client( NEW ltd_app( VALUE #( ) ) )->get( `/preview` && path )->expect_status( 404 ).
    ENDLOOP.
    NEW zcl_axp_test_client( NEW ltd_app( VALUE #( ) ) )->post( `/preview` )->expect_status( 404 ).
    " * is every system; it is no pattern
    NEW zcl_axp_test_client( NEW ltd_app( VALUE #( ( `*` ) ) ) )->get( `/preview` )->expect_status( 200 ).
    NEW zcl_axp_test_client( NEW ltd_app( VALUE #( ( |{ sy-sysid(1) }*| ) ) ) )->get( `/preview` )->expect_status( 404 ).
  ENDMETHOD.


  METHOD service_at_the_root.
    DATA(client) = NEW zcl_axp_test_client( NEW ltd_root_app( ) ).
    has( text = client->get( `/$metadata` )->expect_status( 200 )->body part = `Namespace="S"` ).
    DATA(index) = client->get( `/preview` )->expect_status( 200 )->body.
    has( text = index part = `/preview/Orders/flp.html">` ).
    has( text = index part = `"/$metadata">` ).
    has( text = client->get( `/preview/Orders/manifest.json` )->expect_status( 200 )->body part = `"mainService":{"uri":"/",` ).
  ENDMETHOD.


  METHOD refused.
    DATA(client) = NEW zcl_axp_test_client( NEW ltd_app( ) ).
    client->get( `/preview/s/First/flp.html` )->expect_status( 404 ).
    client->get( `/preview/s/Nothing/flp.html` )->expect_status( 404 ).
    client->get( `/preview/s/Orders/other.js` )->expect_status( 404 ).
    client->get( `/preview/s/Orders` )->expect_status( 302 ).
    client->post( `/preview/s/Orders/flp.html` )->expect_status( 405 ).
  ENDMETHOD.

ENDCLASS.
