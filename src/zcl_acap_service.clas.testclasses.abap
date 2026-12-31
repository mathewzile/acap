CLASS lcl_setup DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    METHODS constructor IMPORTING service TYPE REF TO zif_axp_handler.
  PRIVATE SECTION.
    DATA service TYPE REF TO zif_axp_handler.
ENDCLASS.

CLASS lcl_setup IMPLEMENTATION.
  METHOD constructor.
    me->service = service.
  ENDMETHOD.

  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/odata` handler = service ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_broken DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_broken IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key nope` ) ).
  ENDMETHOD.
ENDCLASS.


" correct but for the content of an annotation, which only $metadata checks
CLASS lcl_wrong_column DEFINITION FINAL INHERITING FROM zcl_acap_service FOR TESTING.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_wrong_column IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #( ( `service S` ) ( `  @UI.LineItem: [{Value: nope}]` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` ) ).
  ENDMETHOD.
ENDCLASS.


" the ADT console
CLASS lcl_console DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun_out.
    DATA lines TYPE string_table READ-ONLY.
ENDCLASS.

CLASS lcl_console IMPLEMENTATION.
  METHOD if_oo_adt_classrun_out~write.
    APPEND |{ data }| TO lines.
    output = me.
  ENDMETHOD.

  METHOD if_oo_adt_classrun_out~get.
    output = concat_lines_of( table = lines sep = `|` ).
  ENDMETHOD.
ENDCLASS.


" orders, items and notes over the test tables, declared here so that the framework needs no demo class
CLASS lcl_orders DEFINITION FINAL INHERITING FROM zcl_acap_service FOR TESTING.
  PUBLIC SECTION.
    METHODS constructor.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_orders IMPLEMENTATION.
  METHOD constructor.
    super->constructor( zcl_acap_meta_fake=>test_tables( ) ).
  ENDMETHOD.

  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service Orders` )
      ( `@upsert` )
      ( `@cds.search: { customer }` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  total     @readonly` )
      ( `  createdAt @cds.on.insert: $now` )
      ( `  createdBy @cds.on.insert: $user` )
      ( `  changedAt @cds.on.insert: $now @cds.on.update: $now @odata.etag` )
      ( `  changedBy @cds.on.insert: $user @cds.on.update: $user` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` )
      ( `  product @mandatory @Core.Immutable` )
      ( `  price   @mandatory` )
      ( `  composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `entity Notes as projection on zr_acaptestnote` )
      ( `  key orderId, itemNo, noteNo` )
      ( `  association Item : Items on orderId = orderId, itemNo = itemNo` ) ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_subset DEFINITION FINAL INHERITING FROM zcl_acap_service FOR TESTING.
  PUBLIC SECTION.
    METHODS constructor.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_subset IMPLEMENTATION.
  METHOD constructor.
    super->constructor( zcl_acap_meta_fake=>test_tables( ) ).
  ENDMETHOD.

  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service Orders` )
      ( `entity Orders as projection on zr_acaptestorder { key orderId, total as amount }` )
      ( `  changedAt @cds.on.insert: $now @cds.on.update: $now` )
      ( `  association Same : Orders[] on orderId = orderId` )
      ( `  association Self : Orders on orderId = orderId` ) ).
  ENDMETHOD.
ENDCLASS.


" grants the objects of the list, whatever the fields
CLASS lcl_grants DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_acap_authority.
    DATA objects TYPE string_table.
ENDCLASS.

CLASS lcl_grants IMPLEMENTATION.
  METHOD zif_acap_authority~check.
    result = xsdbool( line_exists( objects[ table_line = object ] ) ).
  ENDMETHOD.
ENDCLASS.


CLASS lcl_secured DEFINITION FINAL INHERITING FROM zcl_acap_service FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_acap_handler.
    METHODS constructor IMPORTING objects TYPE string_table OPTIONAL.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_secured IMPLEMENTATION.
  METHOD constructor.
    super->constructor( zcl_acap_meta_fake=>test_tables( ) ).
    DATA(grants) = NEW lcl_grants( ).
    grants->objects = objects.
    authority = grants.
    register( phase = zif_acap_handler=>phase-on entity = `` event = `Ping` handler = me ).
    register( phase = zif_acap_handler=>phase-on entity = `` event = `Reset` handler = me ).
  ENDMETHOD.

  METHOD zif_acap_handler~handle.
  ENDMETHOD.

  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `@requires: 'ZSERVICE'` ) ( `service Orders` )
      ( `entity Orders as projection on zr_acaptestorder` ) ( `  key orderId` )
      ( `  association Items : Items[] on orderId = orderId` )
      ( `@requires: ['ZITEMS', 'ZALL AREA=X']` )
      ( `entity Items as projection on zr_acaptestitem` ) ( `  key orderId, itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `action Ping()` )
      ( `@requires: 'ZRESET'` ) ( `action Reset()` ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_service DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS run_in_adt FOR TESTING.
    METHODS requires FOR TESTING.
    METHODS hidden_is_unknown FOR TESTING.
    METHODS service_document FOR TESTING.
    METHODS metadata FOR TESTING.
    METHODS metadata_etag FOR TESTING.
    METHODS metadata_with_encoded_dollar FOR TESTING.
    METHODS head_has_no_body FOR TESTING.
    METHODS wrong_method FOR TESTING.
    METHODS reads FOR TESTING.
    METHODS read_errors FOR TESTING.
    METHODS unknown_resource FOR TESTING.
    METHODS post_wrong_target FOR TESTING.
    METHODS versions FOR TESTING.
    METHODS broken_declaration FOR TESTING.
    METHODS write_refusals FOR TESTING.
    METHODS write_through_missing_parent FOR TESTING.
    METHODS client
      IMPORTING service       TYPE REF TO zif_axp_handler OPTIONAL
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_client.
    METHODS odata_402 FOR TESTING.
ENDCLASS.


CLASS ltc_service IMPLEMENTATION.

  METHOD client.
    result = NEW #( app_setup = NEW lcl_setup( COND #( WHEN service IS BOUND THEN service
                                                       ELSE NEW lcl_orders( ) ) ) ).
  ENDMETHOD.


  METHOD run_in_adt.
    DATA(console) = NEW lcl_console( ).
    NEW lcl_orders( )->if_oo_adt_classrun~main( console ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE string_table( ( `LCL_ORDERS: the declaration is correct. Entities: 3, actions and functions: 0` ) )
      act = console->lines ).

    " the third line quotes the declaration
    console = NEW #( ).
    NEW lcl_wrong_column( )->if_oo_adt_classrun~main( console ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( console->lines ) ).
    cl_abap_unit_assert=>assert_equals( exp = `LCL_WRONG_COLUMN: the declaration is wrong` act = console->lines[ 1 ] ).
    cl_abap_unit_assert=>assert_char_cp( exp = `line 2: *nope*` act = console->lines[ 2 ] ).
    cl_abap_unit_assert=>assert_equals( exp = `  @UI.LineItem: [{Value: nope}]` act = console->lines[ 3 ] ).

    console = NEW #( ).
    NEW lcl_broken( )->if_oo_adt_classrun~main( console ).
    cl_abap_unit_assert=>assert_equals( exp = `LCL_BROKEN: the declaration is wrong` act = console->lines[ 1 ] ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*nope*` act = console->lines[ 2 ] ).
  ENDMETHOD.


  METHOD requires.
    " nothing of a service for a user without its authorization, $metadata and actions included
    DATA(json) = VALUE zif_acap_exec=>ty_headers( ( name = `content-type` value = `application/json` ) ).
    DATA(none) = client( service = NEW lcl_secured( ) ).
    LOOP AT VALUE string_table( ( `/odata` ) ( `/odata/$metadata` ) ( `/odata/Orders?$top=0` ) ( `/odata/Orders/$count` ) ) INTO DATA(url).
      none->get( url )->expect_status( 403 ).
    ENDLOOP.
    none->request( method = `POST` url = `/odata/Ping` body = `{}` headers = json )->expect_status( 403 ).

    DATA(some) = client( service = NEW lcl_secured( VALUE #( ( `ZSERVICE` ) ) ) ).
    some->get( `/odata/$metadata` )->expect_status( 200 ).
    some->get( `/odata/Orders?$top=0` )->expect_status( 200 ).
    some->request( method = `POST` url = `/odata/Ping` body = `{}` headers = json )->expect_status( 204 ).
    some->request( method = `POST` url = `/odata/Reset` body = `{}` headers = json )->expect_status( 403 ).
    " the items, also by way of the orders
    LOOP AT VALUE string_table( ( `/odata/Items?$top=0` ) ( `/odata/Orders?$top=0&$filter=Items/any(i:i/itemNo eq '1')` )
                                ( `/odata/Orders?$top=0&$orderby=Items/$count` )
                                ( `/odata/Orders?$apply=filter(Items/any(i:i/itemNo eq '1'))` ) ) INTO url.
      some->get( url )->expect_status( 403 ).
    ENDLOOP.

    DATA(all) = client( service = NEW lcl_secured( VALUE #( ( `ZSERVICE` ) ( `ZALL` ) ( `ZRESET` ) ) ) ).
    all->get( `/odata/Items?$top=0` )->expect_status( 200 ).
    all->get( `/odata/Orders?$top=0&$filter=Items/any(i:i/itemNo eq '1')` )->expect_status( 200 ).
    all->request( method = `POST` url = `/odata/Reset` body = `{}` headers = json )->expect_status( 204 ).
  ENDMETHOD.


  METHOD hidden_is_unknown.
    " a hidden column is answered like a name that nobody ever used: nothing tells that it exists
    DATA(c) = client( service = NEW lcl_subset( ) ).
    c->get( `/odata/Orders?$top=0&$filter=amount gt 1&$select=amount` )->expect_status( 200 ).
    LOOP AT VALUE string_table(
        ( `/odata/Orders?$select=#` ) ( `/odata/Orders?$filter=# eq 'x'` ) ( `/odata/Orders?$filter=contains(#,'x')` )
        ( `/odata/Orders?$orderby=#` ) ( `/odata/Orders?$orderby=Self/#` ) ( `/odata/Orders?$filter=Self/# eq 'x'` )
        ( `/odata/Orders?$filter=Same/any(s:s/# eq 'x')` ) ( `/odata/Orders?$compute=concat(#,'x') as y` )
        ( `/odata/Orders?$apply=groupby((#))` ) ( `/odata/Orders?$apply=filter(# eq 'x')` )
        ( `/odata/Orders?$apply=aggregate(# with max as y)` ) ( `/odata/Orders?$apply=groupby((Self/#))` )
        ( `/odata/Orders?$expand=Same($select=#)` ) ( `/odata/Orders?$expand=Same($filter=# eq 'x')` )
        ( `/odata/Orders?$expand=Same($orderby=#)` ) ( `/odata/Orders('A1')/#` ) ) INTO DATA(url).
      LOOP AT VALUE string_table( ( `customer` ) ( `changedAt` ) ( `total` ) ) INTO DATA(name).
        DATA(hidden) = c->get( replace( val = url sub = `#` with = name occ = 0 ) ).
        DATA(invented) = c->get( replace( val = url sub = `#` with = `zebra` occ = 0 ) ).
        " the $filter inside an $expand is looked at when there are rows to expand
        cl_abap_unit_assert=>assert_true( act = xsdbool( ( hidden->status >= 400 AND hidden->status < 500 ) OR url CS `($filter` )
                                          msg = |{ url } { name }| ).
        cl_abap_unit_assert=>assert_equals( exp = invented->status act = hidden->status msg = |{ url } { name }| ).
        cl_abap_unit_assert=>assert_equals( exp = replace( val = invented->body sub = `zebra` with = name occ = 0 )
                                            act = hidden->body msg = |{ url } { name }| ).
      ENDLOOP.
    ENDLOOP.
    " nor may a cache answer for the service: neither a list without a change date nor an error
    c->get( `/odata/Orders?$top=0` )->expect_header( name = `cache-control` expected = `no-cache` ).
    c->get( `/odata/Orders('NO_SUCH')` )->expect_status( 404 )->expect_header( name = `cache-control` expected = `no-store` ).
    DATA(document) = c->get( `/odata/$metadata` ).
    cl_abap_unit_assert=>assert_false( xsdbool( contains( val = to_lower( document->body ) sub = `customer` ) ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( contains( val = to_lower( document->body ) sub = `changedat` ) ) ).
  ENDMETHOD.


  METHOD write_through_missing_parent.
    " the parent does not exist: nothing is written, whatever the child is
    DATA(json) = VALUE zif_acap_exec=>ty_headers( ( name = `content-type` value = `application/json` ) ).
    client( )->request( method = `POST` url = `/odata/Orders(%27NO_SUCH_ORDER%27)/Items` body = `{"itemNo":"0001"}`
                        headers = json )->expect_status( 404 ).
    client( )->request( method = `PATCH` url = `/odata/Orders(%27NO_SUCH_ORDER%27)/Items(orderId=%27NO_SUCH_ORDER%27,itemNo=%270001%27)`
                        body = `{}` headers = json )->expect_status( 404 ).
    client( )->request( method = `DELETE` url = `/odata/Orders(%27NO_SUCH_ORDER%27)/Items(orderId=%27NO_SUCH_ORDER%27,itemNo=%270001%27)`
                      )->expect_status( 404 ).
    " a POST to one child is no create
    client( )->request( method = `POST` url = `/odata/Orders(%27NO_SUCH_ORDER%27)/Items(orderId=%27NO_SUCH_ORDER%27,itemNo=%270001%27)`
                        body = `{}` headers = json )->expect_status( 405 ).
  ENDMETHOD.


  METHOD write_refusals.
    " none of these reaches the database
    client( )->request( method = `POST` url = `/odata/Orders(%27A%27)` body = `{}` )->expect_status( 405 ).
    client( )->request( method = `PATCH` url = `/odata/Orders` body = `{}` )->expect_status( 405 ).
    " a property is set with {"value": ...}, or with PUT .../$value; a key cannot be set
    client( )->request( method = `PUT` url = `/odata/Orders(%27A%27)/customer` body = `{}` )->expect_status( 400 ).
    client( )->request( method = `PUT` url = `/odata/Orders(%27A%27)/orderId` body = `{"value":"B"}` )->expect_status( 400 ).
    client( )->request( method = `PATCH` url = `/odata/Orders(%27A%27)/customer` body = `{}` )->expect_status( 405 ).
    client( )->request( method = `POST` url = `/odata/Orders` body = `abc`
                        headers = VALUE #( ( name = `content-type` value = `application/json` ) ) )->expect_status( 400 ).
    client( )->request( method = `POST` url = `/odata/Orders` body = `[1]`
                        headers = VALUE #( ( name = `content-type` value = `application/json` ) ) )->expect_status( 400 ).
    client( )->request( method = `POST` url = `/odata/Orders` body = `{"nope":1}`
                        headers = VALUE #( ( name = `content-type` value = `application/json` ) ) )->expect_status( 400 ).
    client( )->request( method = `OPTIONS` url = `/odata/Orders` )->expect_status( 501 ).
  ENDMETHOD.


  METHOD service_document.
    client( )->get( `/odata` )->expect_status( 200
      )->expect_header( name = `odata-version` expected = `4.0`
      )->expect_header( name = `content-type` expected = `application/json;odata.metadata=minimal`
      )->expect_body( `{"@odata.context":"$metadata","value":[{"name":"Orders","kind":"EntitySet","url":"Orders"},`
                   && `{"name":"Items","kind":"EntitySet","url":"Items"},{"name":"Notes","kind":"EntitySet","url":"Notes"}]}` ).
    client( )->get( `/odata/` )->expect_status( 200 ).
  ENDMETHOD.


  METHOD metadata.
    DATA(response) = client( )->get( `/odata/$metadata` )->expect_status( 200
      )->expect_header( name = `odata-version` expected = `4.0`
      )->expect_header( name = `content-type` expected = `application/xml` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = response->body sub = `<EntityType Name="Orders">` ) >= 0 ) ).
  ENDMETHOD.


  METHOD metadata_etag.
    DATA(orders) = zcl_acap_condition=>tag_of_text( client( )->get( `/odata/$metadata` )->body ).
    DATA(json) = zcl_acap_condition=>tag_of_text( client( )->get( `/odata/$metadata?$format=json` )->body ).
    cl_abap_unit_assert=>assert_differs( exp = orders act = json ).
    client( )->get( `/odata/$metadata` )->expect_header( name = `etag` expected = orders
      )->expect_header( name = `cache-control` expected = `no-cache` ).
    client( )->request( method = `HEAD` url = `/odata/$metadata` )->expect_header( name = `etag` expected = orders ).
    DATA(known) = VALUE zif_acap_exec=>ty_headers( ( name = `if-none-match` value = orders ) ).
    DATA(same) = client( )->request( method = `GET` url = `/odata/$metadata` headers = known )->expect_status( 304
      )->expect_header( name = `etag` expected = orders
      )->expect_header( name = `content-type` expected = `application/xml` ).
    cl_abap_unit_assert=>assert_initial( same->body ).
    client( )->request( method = `HEAD` url = `/odata/$metadata` headers = known )->expect_status( 304 ).
    " another format, another document or a changed declaration is another tag
    client( )->request( method = `GET` url = `/odata/$metadata?$format=json` headers = known )->expect_status( 200 ).
    client( )->request( method = `GET` url = `/odata` headers = known )->expect_status( 200 ).
    client( service = NEW lcl_subset( ) )->request( method = `GET` url = `/odata/$metadata` headers = known )->expect_status( 200 ).
  ENDMETHOD.


  METHOD metadata_with_encoded_dollar.
    client( )->get( `/odata/%24metadata` )->expect_status( 200 ).
  ENDMETHOD.


  METHOD head_has_no_body.
    DATA(response) = client( )->request( method = `HEAD` url = `/odata` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_initial( response->body ).
  ENDMETHOD.


  METHOD wrong_method.
    client( )->post( url = `/odata/$metadata` body = `{}` )->expect_status( 405
      )->expect_header( name = `allow` expected = `GET, HEAD`
      )->expect_header( name = `odata-version` expected = `4.0` ).
  ENDMETHOD.


  METHOD reads.
    " $top=0 never reaches the database, so the answer does not depend on its content
    client( )->get( `/odata/Orders?$top=0` )->expect_status( 200
      )->expect_header( name = `content-type` expected = `application/json;odata.metadata=minimal`
      )->expect_body( `{"@odata.context":"$metadata#Orders","value":[]}` ).
    client( )->request( method = `GET` url = `/odata/Orders?$top=0`
                        headers = VALUE #( ( name = `accept` value = `application/json;odata.metadata=minimal;IEEE754Compatible=true` ) )
      )->expect_status( 200
      )->expect_header( name = `content-type` expected = `application/json;odata.metadata=minimal;IEEE754Compatible=true` ).
    client( )->request( method = `HEAD` url = `/odata/Orders?$top=0` )->expect_status( 200 ).
    client( )->get( `/odata/Orders/$count` )->expect_status( 200
      )->expect_header( name = `content-type` expected = `text/plain` ).
    client( )->get( `/odata/Orders('NO_SUCH_ORDER')` )->expect_status( 404 ).
    client( )->get( `/odata/Orders('NO_SUCH_ORDER')/customer` )->expect_status( 404 ).
    client( )->get( `/odata/Items(orderId='NO_SUCH_ORDER',itemNo='0001')` )->expect_status( 404 ).
  ENDMETHOD.


  METHOD read_errors.
    client( )->get( `/odata/Orders?$top=abc` )->expect_status( 400 ).
    client( )->get( `/odata/Orders?$select=nope` )->expect_status( 400 ).
    client( )->get( `/odata/Orders?$filter=nope eq 1` )->expect_status( 400 ).
    client( )->get( `/odata/Orders?$filter=total gt 1 and` )->expect_status( 400 ).
    client( )->get( `/odata/Orders?$filter=customer eq null&$top=0` )->expect_status( 200 ).
    client( )->get( `/odata/Orders?$search=%20` )->expect_status( 400 ).
    client( )->get( `/odata/Orders?$compute=x` )->expect_status( 400 ).
    " a valid filter; $top=0 keeps the answer independent of the content of the table
    client( )->get( `/odata/Orders?$filter=customer eq 'x' or total ge 5.5&$top=0` )->expect_status( 200
      )->expect_body( `{"@odata.context":"$metadata#Orders","value":[]}` ).
    client( )->get( `/odata/Orders('A1')/Items/more` )->expect_status( 501 ).
    client( )->get( `/odata/Orders(1)` )->expect_status( 400 ).
    client( )->request( method = `GET` url = `/odata/Orders?$top=0`
                        headers = VALUE #( ( name = `accept` value = `application/xml` ) ) )->expect_status( 406 ).
    client( )->post( url = `/odata/Orders` body = `{}` )->expect_status( 400 ).
  ENDMETHOD.


  METHOD post_wrong_target.
    " each wrong POST says what to do instead
    DATA(single) = client( )->post( url = `/odata/Orders('A1')` body = `{}` )->expect_status( 405 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = single->body sub = `POST Orders creates one` ) >= 0 ) ).
    DATA(property) = client( )->post( url = `/odata/Orders('A1')/customer` body = `{}` )->expect_status( 405 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = property->body sub = `use PUT to set it` ) >= 0 ) ).
    DATA(count) = client( )->post( url = `/odata/Orders/$count` body = `{}` )->expect_status( 405 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = count->body sub = `read only` ) >= 0 ) ).
  ENDMETHOD.


  METHOD unknown_resource.
    client( )->get( `/odata/Nope` )->expect_status( 404
      )->expect_header( name = `odata-version` expected = `4.0` ).
  ENDMETHOD.


  METHOD versions.
    DATA(c) = client( ).
    c->request( method = `GET` url = `/odata/$metadata`
                headers = VALUE #( ( name = `odata-maxversion` value = `4.0` ) ) )->expect_status( 200 ).
    c->request( method = `GET` url = `/odata/$metadata`
                headers = VALUE #( ( name = `odata-maxversion` value = `4.01` ) ( name = `odata-version` value = `4.01` ) )
              )->expect_status( 200 ).
    c->request( method = `GET` url = `/odata/$metadata`
                headers = VALUE #( ( name = `odata-maxversion` value = `3.0` ) ) )->expect_status( 501 ).
    c->request( method = `GET` url = `/odata/$metadata`
                headers = VALUE #( ( name = `odata-version` value = `5.0` ) ) )->expect_status( 501 ).
    c->request( method = `GET` url = `/odata/$metadata`
                headers = VALUE #( ( name = `odata-maxversion` value = `four` ) ) )->expect_status( 400 ).
  ENDMETHOD.


  METHOD odata_402.
    DATA(c) = client( ).
    c->request( method = `QUERY` url = `/odata/Orders` body = `$top=0`
                headers = VALUE #( ( name = `content-type` value = `text/plain` ) ) )->expect_status( 200 ).
    DATA(max_402) = VALUE zif_acap_exec=>ty_header( name = `odata-maxversion` value = `4.02` ).
    c->request( method = `GET` url = `/odata/Orders?$top=0` headers = VALUE #( ( max_402 ) )
      )->expect_status( 200 )->expect_header( name = `odata-version` expected = `4.02`
      )->expect_header( name = `vary` expected = `OData-MaxVersion, Accept-Language` ).
    c->request( method = `GET` url = `/odata/Orders?$top=0`
                headers = VALUE #( ( name = `odata-maxversion` value = `4.01` ) )
      )->expect_status( 200 )->expect_header( name = `odata-version` expected = `4.01` ).
    c->request( method = `GET` url = `/odata/Orders?$top=0`
                headers = VALUE #( ( name = `odata-maxversion` value = `4.0` ) )
      )->expect_status( 200 )->expect_header( name = `odata-version` expected = `4.0` ).
    c->get( `/odata/Orders?$top=0` )->expect_status( 200 )->expect_header( name = `odata-version` expected = `4.0` ).
    " an error carries the negotiated version too
    c->request( method = `GET` url = `/odata/Nope` headers = VALUE #( ( max_402 ) )
      )->expect_status( 404 )->expect_header( name = `odata-version` expected = `4.02` ).
    c->request( method = `GET` url = `/odata/Orders?$top=0`
                headers = VALUE #( ( name = `odata-version` value = `4.02` ) ) )->expect_status( 200 ).
    c->request( method = `GET` url = `/odata/Orders?$top=0`
                headers = VALUE #( ( name = `odata-version` value = `4.03` ) ) )->expect_status( 501 ).
    " $key, an empty $expand, the key as a path segment
    c->get( `/odata/Orders?$top=0&$select=$key` )->expect_status( 200
      )->expect_body( `{"@odata.context":"$metadata#Orders(orderId)","value":[]}` ).
    c->get( `/odata/Orders?$top=0&$expand=` )->expect_status( 200 ).
    c->get( `/odata/Orders/NO_SUCH_ORDER` )->expect_status( 404 ).
    c->get( `/odata/Orders/NO_SUCH_ORDER/Items?$top=0` )->expect_status( 404 ).
    c->get( `/odata/Items/NO_SUCH_ORDER/0001` )->expect_status( 404 ).
    c->get( `/odata/Items/NO_SUCH_ORDER` )->expect_status( 400 ).
    c->get( `/odata/Orders/$count` )->expect_status( 200 ).
    " 4.01 and higher answered: options without $ and in any case
    c->request( method = `GET` url = `/odata/Orders?top=0` headers = VALUE #( ( max_402 ) )
      )->expect_status( 200 )->expect_body( `{"@odata.context":"$metadata#Orders","value":[]}` ).
    c->request( method = `GET` url = `/odata/Orders?$TOP=0` headers = VALUE #( ( max_402 ) )
      )->expect_status( 200 )->expect_body( `{"@odata.context":"$metadata#Orders","value":[]}` ).
    c->request( method = `GET` url = `/odata/Orders?$TOP=0` )->expect_status( 400 ).
  ENDMETHOD.


  METHOD broken_declaration.
    DATA(response) = client( service = NEW lcl_broken( zcl_acap_meta_fake=>test_tables( ) ) )->get( `/odata` )->expect_status( 500 ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = response->body sub = `entity E: key nope is not a field` ) >= 0 ) ).
  ENDMETHOD.

ENDCLASS.

" fields of other entities, a composition of one, translated texts
CLASS lcl_paths DEFINITION FINAL INHERITING FROM zcl_acap_service FOR TESTING.
  PUBLIC SECTION.
    "! before and after: run around each write of Details
    METHODS constructor IMPORTING before TYPE REF TO zif_acap_handler OPTIONAL
                                  after  TYPE REF TO zif_acap_handler OPTIONAL.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_paths IMPLEMENTATION.
  METHOD constructor.
    super->constructor( zcl_acap_meta_fake=>test_tables( ) ).
    IF before IS BOUND.
      register( phase = zif_acap_handler=>phase-before entity = `Details` handler = before ).
    ENDIF.
    IF after IS BOUND.
      register( phase = zif_acap_handler=>phase-after entity = `Details` handler = after ).
    ENDIF.
  ENDMETHOD.

  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service Paths` )
      ( `@cds.search: { customer, carrier, codeText }` )
      ( `entity Orders as projection on zr_acaptestorder {` )
      ( `  *,` )
      ( `  Detail.carrier,` )
      ( `  Detail.weight as kilos,` )
      ( `  Detail.shipOn @readonly,` )
      ( `  Code.text as codeText` )
      ( `}` )
      ( `  key orderId` )
      ( `  customer @Common.Text: codeText` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `  composition Detail : Details on orderId = orderId` )
      ( `  association Code : Codes on customer = codeId` )
      ( `entity Items as projection on zr_acaptestitem { *, Order.customer as customerName, Order.codeText }` )
      ( `  key orderId, itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `entity Details as projection on zr_acaptestdetail` )
      ( `  key orderId` )
      ( `  carrier, weight, shipOn` )
      ( `entity OrderItems as projection on zr_acaptestorder {` )
      ( `  key orderId, key Items.itemNo, customer, Items.quantity, Items.codeText` )
      ( `}` )
      ( `  association Items : Items[] on orderId = orderId` )
      ( `entity Codes as projection on zr_acaptestcode` )
      ( `  key codeId` )
      ( `  localized text` )
      ( `  composition texts : CodeTexts[] on codeId = codeId` )
      ( `entity CodeTexts as projection on zr_acaptestcodetext` )
      ( `  key codeId, locale` ) ).
  ENDMETHOD.
ENDCLASS.


"! Notes what it is called for; refuses the carrier None and can add to the weight
CLASS ltd_details DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_acap_handler.
    METHODS constructor IMPORTING add TYPE i DEFAULT 0.
    DATA calls TYPE string_table READ-ONLY.
  PRIVATE SECTION.
    DATA add TYPE i.
ENDCLASS.

CLASS ltd_details IMPLEMENTATION.
  METHOD constructor.
    me->add = add.
  ENDMETHOD.

  METHOD zif_acap_handler~handle.
    FIELD-SYMBOLS <row> TYPE zr_acaptestdetail.
    ASSIGN context->data->* TO <row>.
    IF <row>-carrier = 'None'.
      RAISE EXCEPTION NEW zcx_axp_http_error( status = 409 code = `NO_CARRIER` message = `None is no carrier` ).
    ENDIF.
    <row>-weight = <row>-weight + add.
    APPEND |{ context->event } { <row>-carrier } { <row>-weight }| TO calls.
  ENDMETHOD.
ENDCLASS.


CLASS ltc_paths DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS child_handlers_run FOR TESTING.
    METHODS computed_of_missing_is_null FOR TESTING.
    CONSTANTS mine TYPE string VALUE `startswith(orderId,'UT_O')`.
    METHODS setup.
    METHODS teardown.
    METHODS every_query_option FOR TESTING.
    METHODS missing_is_null FOR TESTING.
    METHODS languages FOR TESTING.
    METHODS to_many_gives_rows FOR TESTING.
    METHODS to_many_is_read_only FOR TESTING.
    METHODS association_is_read_only FOR TESTING.
    METHODS written_through_the_parent FOR TESTING.
    METHODS created_with_the_parent FOR TESTING.
    METHODS nested_object FOR TESTING.
    METHODS child_by_its_own_url FOR TESTING.
    METHODS deleted_with_the_parent FOR TESTING.
    METHODS metadata FOR TESTING.
    METHODS seed.
    METHODS send
      IMPORTING method        TYPE string DEFAULT `GET`
                url           TYPE string
                status        TYPE i DEFAULT 200
                body          TYPE string OPTIONAL
                language      TYPE string OPTIONAL
                service       TYPE REF TO zif_axp_handler OPTIONAL
      RETURNING VALUE(result) TYPE string.
    "! The keys that a read shows, in their order, separated by blanks
    METHODS ids
      IMPORTING url           TYPE string
                language      TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string.
    METHODS has
      IMPORTING text TYPE string
                part TYPE string.
    "! carrier and weight of the stored child, - when there is none
    METHODS stored
      IMPORTING id            TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.


CLASS ltc_paths IMPLEMENTATION.

  METHOD setup.
    seed( ).
  ENDMETHOD.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

  METHOD seed.
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    DATA items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    DATA details TYPE STANDARD TABLE OF zr_acaptestdetail WITH EMPTY KEY.
    DATA codes TYPE STANDARD TABLE OF zr_acaptestcode WITH EMPTY KEY.
    DATA texts TYPE STANDARD TABLE OF zr_acaptestcodetext WITH EMPTY KEY.
    zcl_acap_mock=>discard( ).
    " order 2 has no items and no detail, and its customer is no code
    orders = VALUE #( ( orderId = `UT_O1` customer = `UT_C1` ) ( orderId = `UT_O2` customer = `UT_NONE` )
                      ( orderId = `UT_O3` customer = `UT_C2` ) ).
    items = VALUE #( ( orderId = `UT_O1` itemNo = 1 quantity = 5 ) ( orderId = `UT_O1` itemNo = 2 quantity = 7 )
                     ( orderId = `UT_O3` itemNo = 1 quantity = 1 ) ).
    details = VALUE #( ( orderId = `UT_O1` carrier = `Mail` weight = 3 ) ( orderId = `UT_O3` carrier = `Air` ) ).
    codes = VALUE #( ( codeId = `UT_C1` text = `Plain` ) ( codeId = `UT_C2` text = `Other` ) ).
    texts = VALUE #( ( codeId = `UT_C1` locale = `de` text = `Deutsch` ) ( codeId = `UT_C1` locale = `de-CH` text = `Swiss` )
                     ( codeId = `UT_C2` locale = `de` text = `Anderes` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = items ).
    zcl_acap_mock=>insert( table = `zr_acaptestdetail` data = details ).
    zcl_acap_mock=>insert( table = `zr_acaptestcode` data = codes ).
    zcl_acap_mock=>insert( table = `zr_acaptestcodetext` data = texts ).
  ENDMETHOD.

  METHOD send.
    DATA(tested) = COND #( WHEN service IS BOUND THEN service ELSE NEW lcl_paths( ) ).
    DATA(client) = NEW zcl_axp_test_client( app_setup = NEW lcl_setup( tested ) ).
    DATA(response) = client->request( method = method url = `/odata/` && url body = body
      headers = VALUE #( ( name = `content-type` value = `application/json` ) ( name = `accept-language` value = language ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = status act = response->status msg = |{ method } { url } { response->body }| ).
    result = response->body.
  ENDMETHOD.

  METHOD ids.
    DATA(json) = send( url = url language = language ).
    FIND ALL OCCURRENCES OF PCRE `"orderId":"UT_(O\d)"(?:[^{}]*?"itemNo":"000(\d)")?` IN json RESULTS DATA(found).
    LOOP AT found INTO DATA(hit).
      LOOP AT hit-submatches INTO DATA(group) WHERE length > 0.
        result = result && substring( val = json off = group-offset len = group-length ).
      ENDLOOP.
      result = result && ` `.
    ENDLOOP.
    result = condense( result ).
  ENDMETHOD.

  METHOD has.
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = text sub = part ) >= 0 ) msg = |{ part } is not in { text }| ).
  ENDMETHOD.

  METHOD stored.
    DATA(key) = CONV zr_acaptestdetail-orderId( id ).
    SELECT SINGLE carrier, weight FROM zr_acaptestdetail WHERE orderId = @key INTO @DATA(row).
    result = COND #( WHEN sy-subrc = 0 THEN |{ row-carrier } { row-weight }| ELSE `-` ).
  ENDMETHOD.

  METHOD every_query_option.
    TYPES: BEGIN OF ty_case,
             url TYPE string,
             ids TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    DATA(orders) = |Orders?$filter={ mine }|.
    DATA(items) = |Items?$filter={ mine }|.
    LOOP AT VALUE ty_cases(
        ( url = orders ids = `O1 O2 O3` )
        ( url = |{ orders } and carrier eq 'Mail'| ids = `O1` )
        ( url = |{ orders } and 'Mail' eq carrier| ids = `O1` )
        ( url = |{ orders } and carrier ne 'Mail'| ids = `O2 O3` )
        ( url = |{ orders } and not (carrier eq 'Mail')| ids = `O3` )
        ( url = |{ orders } and carrier in ('Mail','Air')| ids = `O1 O3` )
        ( url = |{ orders } and contains(tolower(carrier),'ai')| ids = `O1 O3` )
        ( url = |{ orders } and carrier eq null| ids = `O2` )
        ( url = |{ orders } and carrier ne null| ids = `O1 O3` )
        ( url = |{ orders } and codeText eq 'Plain'| ids = `O1` )
        ( url = |{ orders } and kilos add 1 gt 3| ids = `O1` )
        ( url = |{ orders }&$orderby=codeText desc,orderId&$top=1| ids = `O1` )
        ( url = |{ orders } and carrier ne null&$orderby=carrier| ids = `O3 O1` )
        ( url = |{ orders } and carrier ne null&$orderby=carrier&$skip=1&$top=1&$select=orderId| ids = `O1` )
        ( url = |{ orders }&$search=Air| ids = `O3` )
        ( url = |{ orders }&$search=Plain| ids = `O1` )
        ( url = |{ orders }&$compute=length(codeText) as n&$orderby=orderId&$select=orderId,n| ids = `O1 O2 O3` )
        " through other entities, and fields that lead to such a field themselves
        ( url = |{ orders } and Detail/weight eq 3| ids = `O1` )
        ( url = |{ orders } and Items/any(i:i/customerName eq 'UT_C2')| ids = `O3` )
        ( url = |{ orders } and Items/any(i:i/Order/carrier eq 'Mail')| ids = `O1` )
        ( url = |{ orders } and Items/$count gt 1| ids = `O1` )
        ( url = |{ items } and codeText eq 'Other'| ids = `O31` )
        ( url = |{ items } and Order/carrier eq 'Mail'| ids = `O11 O12` )
        ( url = |{ items }&$orderby=Order/carrier,itemNo desc| ids = `O31 O12 O11` )
        ( url = |{ items }&$orderby=customerName desc,itemNo| ids = `O31 O11 O12` ) ) INTO DATA(case).
      cl_abap_unit_assert=>assert_equals( exp = case-ids act = ids( case-url ) msg = case-url ).
    ENDLOOP.

    has( text = send( url = |{ orders } and carrier eq 'Mail'&$count=true&$top=0| ) part = `"@odata.count":1` ).
    cl_abap_unit_assert=>assert_equals( exp = `1` act = send( url = |Orders/$count?$filter=carrier eq 'Mail' and { mine }| ) ).
    has( text = send( url = |Orders?$apply=filter({ mine } and carrier ne null)/groupby((carrier),aggregate($count as n))| )
         part = `"carrier":"Mail"` ).
    has( text = send( url = |Orders?$apply=filter({ mine })/aggregate(kilos with sum as total)| ) part = `"total":3` ).
    has( text = send( url = |Items?$apply=filter({ mine })/groupby((Order/codeText),aggregate(quantity with sum as q))| )
         part = `"q":12` ).
    " inside $expand, also with the ranking that $top per parent needs
    has( text = send( url = `Items(orderId='UT_O1',itemNo='0001')?$expand=Order($select=carrier,codeText)` )
         part = `"carrier":"Mail","codeText":"Plain"` ).
    DATA(top) = send( url = |{ orders }&$expand=Items($select=itemNo,codeText;$filter=codeText ne 'x';$orderby=codeText,itemNo desc;$top=1)| ).
    has( text = top part = `"itemNo":"0002","codeText":"Plain"` ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = count( val = top sub = `"itemNo"` ) ).
    has( text = send( url = `Orders('UT_O1')?$expand=Detail` ) part = `"Detail":{` ).
    has( text = send( url = `Orders('UT_O1')?$expand=*` ) part = `"Detail":{` ).
  ENDMETHOD.

  METHOD missing_is_null.
    has( text = send( url = `Orders('UT_O2')?$select=carrier,kilos,shipOn,codeText` )
         part = `"carrier":null,"kilos":null,"shipOn":null,"codeText":null` ).
    " a row that is there and has no value
    has( text = send( url = `Orders('UT_O3')?$select=kilos` ) part = `"kilos":0` ).
    send( url = `Orders('UT_O2')/carrier` status = 204 ).
    has( text = send( url = `Orders('UT_O1')/carrier` ) part = `"value":"Mail"` ).
    has( text = send( url = `Orders('UT_O2')?$expand=Detail&$select=orderId` ) part = `"Detail":null` ).
    send( url = `Orders('UT_O2')/Detail` status = 204 ).
  ENDMETHOD.

  METHOD languages.
    TYPES: BEGIN OF ty_case,
             header TYPE string,
             text   TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    LOOP AT VALUE ty_cases( ( header = `de-CH, de;q=0.9` text = `Swiss` ) ( header = `de_CH` text = `Swiss` )
                            ( header = `de` text = `Deutsch` ) ( header = `de-AT` text = `Deutsch` )
                            ( header = `en;q=0.2, DE;q=0.5` text = `Deutsch` )
                            " the first language counts only, then the default text
                            ( header = `fr, de;q=0.5` text = `Plain` ) ( text = `Plain` )
                            ( header = `de' OR '1'='1` text = `Plain` ) ) INTO DATA(case).
      has( text = send( url = `Codes('UT_C1')` language = case-header ) part = |"text":"{ case-text }"| ).
      has( text = send( url = `Orders('UT_O1')?$select=codeText` language = case-header ) part = |"codeText":"{ case-text }"| ).
      has( text = send( url = `Items(orderId='UT_O1',itemNo='0001')` language = case-header ) part = |"codeText":"{ case-text }"| ).
      has( text = send( url = `Orders('UT_O1')?$expand=Code` language = case-header ) part = |"text":"{ case-text }"| ).
      cl_abap_unit_assert=>assert_equals( exp = `O1` msg = case-header
        act = ids( url = |Orders?$filter={ mine } and codeText eq '{ case-text }'| language = case-header ) ).
    ENDLOOP.
    " no translation of its own: the text for the language without the region, sorted by what is shown
    cl_abap_unit_assert=>assert_equals( exp = `O3 O1` act = ids( url      = |Orders?$filter={ mine } and codeText ne null&$orderby=codeText|
                                                                language = `de-CH` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `O1` act = ids( url = |Orders?$filter={ mine }&$search=Swiss| language = `de-CH` ) ).
    " a write changes the default text, and the answer shows the text of the client
    has( text = send( method = `PATCH` url = `Codes('UT_C1')` body = `{"text":"Newer"}` language = `de` ) part = `"text":"Deutsch"` ).
    has( text = send( url = `Codes('UT_C1')` ) part = `"text":"Newer"` ).
    has( text = send( url = `Codes('UT_C1')` language = `de` ) part = `"text":"Deutsch"` ).
    send( method = `PATCH` url = `CodeTexts(codeId='UT_C1',locale='de')` body = `{"text":"Neuer"}` ).
    has( text = send( url = `Codes('UT_C1')` language = `de` ) part = `"text":"Neuer"` ).
  ENDMETHOD.

  METHOD to_many_gives_rows.
    " as a LEFT OUTER JOIN does: the order without items has one row, with an empty key of the item
    DATA(all) = |OrderItems?$filter={ mine }|.
    cl_abap_unit_assert=>assert_equals( exp = `O11 O12 O20 O31` act = ids( all ) ).
    cl_abap_unit_assert=>assert_equals( exp = `O12 O20` act = ids( |{ all }&$skip=1&$top=2| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `O12 O11` act = ids( |{ all } and quantity gt 1&$orderby=quantity desc| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `O20` act = ids( |{ all } and quantity eq null| ) ).
    has( text = send( url = |{ all }&$count=true&$top=1| ) part = `"@odata.count":4` ).
    has( text = send( url = |OrderItems?$apply=filter({ mine })/aggregate(quantity with sum as q)| ) part = `"q":13` ).
    has( text = send( url = `OrderItems(orderId='UT_O1',itemNo='0002')` language = `de` ) part = `"quantity":7,"codeText":"Deutsch"` ).
    has( text = send( url = `OrderItems(orderId='UT_O2',itemNo='0000')` ) part = `"quantity":null` ).
    send( url = `OrderItems(orderId='UT_O1',itemNo='0009')` status = 404 ).
  ENDMETHOD.

  METHOD to_many_is_read_only.
    send( method = `POST` url = `OrderItems` body = `{"orderId":"UT_O9","itemNo":"0001"}` status = 405 ).
    LOOP AT VALUE string_table( ( `PATCH` ) ( `PUT` ) ( `DELETE` ) ) INTO DATA(method).
      send( method = method url = `OrderItems(orderId='UT_O1',itemNo='0001')` body = `{"customer":"x"}` status = 405 ).
    ENDLOOP.
  ENDMETHOD.

  METHOD association_is_read_only.
    " like every read only field: left out of what is written, not refused
    send( method = `PATCH` url = `Orders('UT_O1')` body = `{"codeText":"x","shipOn":"2026-01-01","total":4}` ).
    SELECT SINGLE text FROM zr_acaptestcode WHERE codeId = 'UT_C1' INTO @DATA(text).
    cl_abap_unit_assert=>assert_equals( exp = `Plain` act = |{ text }| ).
    SELECT SINGLE shipOn FROM zr_acaptestdetail WHERE orderId = 'UT_O1' INTO @DATA(shipped).
    cl_abap_unit_assert=>assert_initial( shipped ).
    SELECT SINGLE total FROM zr_acaptestorder WHERE orderId = 'UT_O1' INTO @DATA(total).
    cl_abap_unit_assert=>assert_equals( exp = 4 act = CONV i( total ) ).
    send( method = `PATCH` url = `Items(orderId='UT_O1',itemNo='0001')` body = `{"customerName":"x"}` ).
    SELECT SINGLE customer FROM zr_acaptestorder WHERE orderId = 'UT_O1' INTO @DATA(customer).
    cl_abap_unit_assert=>assert_equals( exp = `UT_C1` act = |{ customer }| ).
  ENDMETHOD.

  METHOD written_through_the_parent.
    " the answer shows the new value; what the body does not name stays
    has( text = send( method = `PATCH` url = `Orders('UT_O1')` body = `{"carrier":"Ship"}` ) part = `"carrier":"Ship","kilos":3` ).
    cl_abap_unit_assert=>assert_equals( exp = `Ship 3` act = stored( `UT_O1` ) ).
    send( method = `PUT` url = `Orders('UT_O1')` body = `{"customer":"UT_C1","kilos":4}` ).
    cl_abap_unit_assert=>assert_equals( exp = `Ship 4` act = stored( `UT_O1` ) ).
    send( method = `PUT` url = `Orders('UT_O1')/carrier` body = `{"value":"Van"}` status = 204 ).
    cl_abap_unit_assert=>assert_equals( exp = `Van 4` act = stored( `UT_O1` ) ).
    " no child yet: null makes none, a value does
    has( text = send( method = `PATCH` url = `Orders('UT_O2')` body = `{"carrier":null}` ) part = `"carrier":null` ).
    cl_abap_unit_assert=>assert_equals( exp = `-` act = stored( `UT_O2` ) ).
    has( text = send( method = `PATCH` url = `Orders('UT_O2')` body = `{"carrier":"Bike"}` ) part = `"carrier":"Bike"` ).
    cl_abap_unit_assert=>assert_equals( exp = `Bike 0` act = stored( `UT_O2` ) ).
    has( text = send( method = `PATCH` url = `Orders('UT_O1')` body = `{"carrier":"x","Detail":{"weight":1}}` status = 400 )
         part = `"target":"carrier"` ).
    seed( ).
    " a value the child refuses
    send( method = `PATCH` url = `Orders('UT_O1')` body = `{"kilos":"many"}` status = 400 ).
  ENDMETHOD.

  METHOD child_handlers_run.
    " a path field written through Orders is a write of Details, with the handlers of Details
    DATA(before) = NEW ltd_details( add = 1 ).
    DATA(after) = NEW ltd_details( ).
    DATA(service) = NEW lcl_paths( before = before after = after ).
    " the child exists: an update; what the before handler changes is stored and shown
    has( text = send( service = service method = `PATCH` url = `Orders('UT_O1')` body = `{"carrier":"Ship"}` )
         part = `"carrier":"Ship","kilos":4` ).
    cl_abap_unit_assert=>assert_equals( exp = `Ship 4` act = stored( `UT_O1` ) ).
    " it does not: a create
    send( service = service method = `PATCH` url = `Orders('UT_O2')` body = `{"carrier":"Bike"}` ).
    cl_abap_unit_assert=>assert_equals( exp = `Bike 1` act = stored( `UT_O2` ) ).
    " with a new parent
    send( service = service method = `POST` url = `Orders` body = `{"orderId":"UT_O5","kilos":2}` status = 201 ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `UPDATE Ship 4` ) ( `CREATE Bike 1` ) ( `CREATE  3` ) )
                                        act = before->calls ).
    cl_abap_unit_assert=>assert_equals( exp = before->calls act = after->calls ).
    " a write of the parent alone does not touch the child
    send( service = service method = `PATCH` url = `Orders('UT_O1')` body = `{"customer":"UT_C2"}` ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( before->calls ) ).
    " the refusal of the child refuses the whole request
    has( text = send( service = service method = `PATCH` url = `Orders('UT_O1')` body = `{"carrier":"None"}` status = 409 )
         part = `None is no carrier` ).
  ENDMETHOD.

  METHOD computed_of_missing_is_null.
    CONSTANTS compute TYPE string VALUE `$compute=concat(carrier,'x') as a,kilos add 1 as b,kilos div 2.5 as c,length(carrier) as d`.
    CONSTANTS none TYPE string VALUE `"a":null,"b":null,"c":null,"d":null`.
    has( text = send( url = `Orders('UT_O2')?$select=orderId,a,b,c,d&` && compute ) part = none ).
    has( text = send( url = `Orders?$filter=orderId eq 'UT_O2'&$select=orderId,a,b,c,d&` && compute ) part = none ).
    " a row that is there and has no value: 0 is a value
    has( text = send( url = `Orders('UT_O3')?$select=orderId,a,b,d&` && compute ) part = `"a":"Airx","b":1,"d":3` ).
    " an entity without fields of others still has values
    has( text = send( url = `Details('UT_O3')?$select=orderId,e&$compute=concat(carrier,'x') as e` ) part = `"e":"Airx"` ).
    " inside $expand, also with the rows counted per parent
    has( text = send( url = `Items(orderId='UT_O1',itemNo='0001')?$expand=Order($select=orderId,a,b,c,d;` && compute && `)` )
         part = `"a":"Mailx","b":4` ).
    LOOP AT VALUE string_table( ( `` ) ( `$top=1;` ) ) INTO DATA(limit).
      has( text = send( url = |Codes('UT_C2')?$expand=texts({ limit }$select=codeId,f;$compute=concat(text,'x') as f)| )
           part = `"f":"Anderesx"` ).
    ENDLOOP.
    " sorted by it, and through an association
    has( text = send( url = `Orders?$filter=` && mine && `&$select=orderId,a&$orderby=a desc,orderId&` && compute ) part = `"a":null` ).
    has( text = send( url = `Orders?$filter=` && mine && `&$select=orderId,a&$orderby=Code/text&` && compute ) part = `"a":null` ).
  ENDMETHOD.

  METHOD created_with_the_parent.
    has( text = send( method = `POST` url = `Orders` body = `{"orderId":"UT_O5","customer":"UT_C1","carrier":"Mail","kilos":2}` status = 201 )
         part = `"carrier":"Mail","kilos":2` ).
    cl_abap_unit_assert=>assert_equals( exp = `Mail 2` act = stored( `UT_O5` ) ).
    send( method = `POST` url = `Orders` body = `{"orderId":"UT_O6","Detail":{"carrier":"Air"}}` status = 201 ).
    cl_abap_unit_assert=>assert_equals( exp = `Air 0` act = stored( `UT_O6` ) ).
    send( method = `POST` url = `Orders` body = `{"orderId":"UT_O7","carrier":null,"Detail":null}` status = 400 ).
    seed( ).
    send( method = `POST` url = `Orders` body = `{"orderId":"UT_O7","Detail":null}` status = 201 ).
    cl_abap_unit_assert=>assert_equals( exp = `-` act = stored( `UT_O7` ) ).
    send( method = `POST` url = `Orders` body = `{"orderId":"UT_O8","Detail":[{"carrier":"Air"}]}` status = 400 ).
  ENDMETHOD.

  METHOD nested_object.
    send( method = `PATCH` url = `Orders('UT_O1')` body = `{"Detail":{"weight":9}}` ).
    cl_abap_unit_assert=>assert_equals( exp = `Mail 9` act = stored( `UT_O1` ) ).
    " the link comes from the parent
    send( method = `PATCH` url = `Orders('UT_O2')` body = `{"Detail":{"orderId":"UT_O2","carrier":"Air"}}` ).
    cl_abap_unit_assert=>assert_equals( exp = `Air 0` act = stored( `UT_O2` ) ).
    send( method = `PUT` url = `Orders('UT_O1')` body = `{"customer":"UT_C1","Detail":{"weight":8}}` ).
    cl_abap_unit_assert=>assert_equals( exp = ` 8` act = stored( `UT_O1` ) ).
    send( method = `PATCH` url = `Orders('UT_O1')` body = `{"Detail":null}` ).
    cl_abap_unit_assert=>assert_equals( exp = `-` act = stored( `UT_O1` ) ).
    send( method = `PATCH` url = `Orders('UT_O1')` body = `{"Detail":"x"}` status = 400 ).
  ENDMETHOD.

  METHOD child_by_its_own_url.
    has( text = send( url = `Orders('UT_O1')/Detail` ) part = `"carrier":"Mail"` ).
    send( method = `PATCH` url = `Orders('UT_O1')/Detail` body = `{"carrier":"Air"}` ).
    cl_abap_unit_assert=>assert_equals( exp = `Air 3` act = stored( `UT_O1` ) ).
    send( method = `PATCH` url = `Orders('UT_O2')/Detail` body = `{"carrier":"Bike"}` status = 201 ).
    cl_abap_unit_assert=>assert_equals( exp = `Bike 0` act = stored( `UT_O2` ) ).
    send( method = `DELETE` url = `Orders('UT_O1')/Detail` status = 204 ).
    cl_abap_unit_assert=>assert_equals( exp = `-` act = stored( `UT_O1` ) ).
    send( method = `DELETE` url = `Orders('UT_O1')/Detail` status = 404 ).
    seed( ).
    send( method = `POST` url = `Orders('UT_O1')/Detail` body = `{"carrier":"Air"}` status = 405 ).
    send( url = `Orders('UT_O1')/Detail('UT_O1')` status = 400 ).
    send( method = `PATCH` url = `Orders('UT_O0')/Detail` body = `{"carrier":"Air"}` status = 404 ).
  ENDMETHOD.

  METHOD deleted_with_the_parent.
    send( method = `DELETE` url = `Orders('UT_O1')` status = 204 ).
    cl_abap_unit_assert=>assert_equals( exp = `-` act = stored( `UT_O1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Air 0` act = stored( `UT_O3` ) ).
  ENDMETHOD.

  METHOD metadata.
    DATA(xml) = send( url = `$metadata` ).
    has( text = xml part = `<NavigationProperty Name="Detail" Type="Paths.Details" Partner="up_"><OnDelete Action="Cascade"/>` ).
    has( text = xml part = `<NavigationProperty Name="Items" Type="Collection(Paths.Items)" Partner="up_">` ).
    has( text = xml part = `<Property Name="carrier" Type="Edm.String" MaxLength="40"/><Property Name="kilos" Type="Edm.Int32"/>` ).
    has( text = xml part = `<Annotations Target="Paths.Orders/codeText"><Annotation Term="Core.Computed" Bool="true"/>` ).
    has( text = xml part = `<Annotations Target="Paths.Orders/customer"><Annotation Term="Common.Text" Path="codeText"/>` ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = count( val = xml sub = `<NavigationProperty Name="Detail"` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( xml CS `Target="Paths.Orders/carrier"` ) ).
    DATA(json) = send( url = `$metadata?$format=json` ).
    has( text = json part = `"Detail":{"$Kind":"NavigationProperty","$Type":"Paths.Details"` ).
    has( text = json part = `"@Common.Text":{"$Path":"codeText"}` ).
  ENDMETHOD.

ENDCLASS.


" a user with the customers ACME; the administrator flag is what AUTHORITY-CHECK would answer
CLASS lcl_authority DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_acap_authority.
    CLASS-DATA admin TYPE abap_bool.
ENDCLASS.

CLASS lcl_authority IMPLEMENTATION.
  METHOD zif_acap_authority~check.
    result = xsdbool( admin = abap_true AND object = `ZACAP_ADMIN` ).
  ENDMETHOD.
  METHOD zif_acap_authority~attribute.
    IF name = `customers`.
      result = VALUE #( ( `ACME` ) ( `O'Brien` ) ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.


CLASS lcl_restricted DEFINITION FINAL INHERITING FROM zcl_acap_service FOR TESTING.
  PUBLIC SECTION.
    METHODS constructor.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_restricted IMPLEMENTATION.
  METHOD constructor.
    super->constructor( zcl_acap_meta_fake=>test_tables( ) ).
    authority = NEW lcl_authority( ).
  ENDMETHOD.

  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service Restricted` )
      ( `@restrict: [` )
      ( `  { grant: ['READ', 'UPDATE', 'DELETE', 'Touch'], where: (createdBy = $user) },` )
      ( `  { grant: 'CREATE', where: (customer = $user.customers) },` )
      ( `  { grant: '*', to: 'zacap_admin' }` )
      ( `]` )
      ( `@cds.search: { customer }` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  createdBy @cds.on.insert: $user` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `@restrict: [{ grant: ['READ', 'WRITE'], where: 'Order.createdBy = $user' }];` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `@readonly` )
      ( `entity AllItems as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `@restrict: [{ grant: 'READ' }]` )
      ( `@Capabilities.UpdateRestrictions.Updatable: false @Capabilities.DeleteRestrictions.Deletable: false` )
      ( `entity ReadOnlyOrders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `action Touch on Orders ()` ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_restrict DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    CONSTANTS mine TYPE string VALUE `$filter=startswith(orderId,%27UT_R%27)`.
    METHODS setup.
    METHODS teardown.
    METHODS only_own_rows_are_read FOR TESTING.
    METHODS expand_and_paths FOR TESTING.
    METHODS queries_cannot_reach_in FOR TESTING.
    METHODS writes_to_other_rows FOR TESTING.
    METHODS create_must_match FOR TESTING.
    METHODS operation_on_another_row FOR TESTING.
    METHODS through_the_parent FOR TESTING.
    METHODS role_without_condition FOR TESTING.
    METHODS grants_and_user_values FOR TESTING RAISING cx_static_check.
    METHODS wrong_declarations FOR TESTING.
    "! The rows again: a refused request has rolled them back
    METHODS seed.
    METHODS client
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_client.
    METHODS send
      IMPORTING method        TYPE string
                url           TYPE string
                status        TYPE i
                body          TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string.
ENDCLASS.


CLASS ltc_restrict IMPLEMENTATION.

  METHOD setup.
    lcl_authority=>admin = abap_false.
    seed( ).
  ENDMETHOD.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

  METHOD seed.
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    DATA items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    zcl_acap_mock=>discard( ).
    orders = VALUE #( ( orderId = `UT_R1` customer = `ACME` createdBy = cl_abap_context_info=>get_user_technical_name( ) )
                      ( orderId = `UT_R2` customer = `SECRET` createdBy = `SOMEONE` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    items = VALUE #( ( orderId = `UT_R1` itemNo = `0001` product = `OWN` )
                     ( orderId = `UT_R2` itemNo = `0001` product = `HIDDEN` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = items ).
  ENDMETHOD.

  METHOD client.
    result = NEW #( app_setup = NEW lcl_setup( NEW lcl_restricted( ) ) ).
  ENDMETHOD.

  METHOD send.
    DATA(response) = client( )->request( method = method url = url body = body
      headers = VALUE #( ( name = `content-type` value = `application/json` ) ( name = `if-match` value = `*` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = status act = response->status msg = |{ method } { url } { response->body }| ).
    result = response->body.
  ENDMETHOD.

  METHOD only_own_rows_are_read.
    DATA(list) = send( method = `GET` url = |/odata/Orders?{ mine }&$count=true| status = 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( list CS `UT_R1` AND NOT list CS `UT_R2` AND list CS `"@odata.count":1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `1` act = send( method = `GET` url = |/odata/Orders/$count?{ mine }| status = 200 ) ).
    DATA(total) = send( method = `GET` status = 200
                        url = `/odata/Orders?$apply=filter(startswith(orderId,%27UT_R%27))/aggregate($count%20as%20n)` ).
    cl_abap_unit_assert=>assert_true( xsdbool( total CS `"n":1` ) ).
    send( method = `GET` url = `/odata/Orders(%27UT_R1%27)` status = 200 ).
    send( method = `GET` url = `/odata/Orders(%27UT_R2%27)` status = 404 ).
    seed( ).
    send( method = `GET` url = `/odata/Orders(%27UT_R2%27)/customer` status = 404 ).
    seed( ).
    send( method = `GET` url = `/odata/Orders(%27UT_R2%27)/Items` status = 404 ).
  ENDMETHOD.

  METHOD expand_and_paths.
    " a condition through an association
    DATA(items) = send( method = `GET` url = |/odata/Items?{ mine }| status = 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( items CS `OWN` AND NOT items CS `HIDDEN` ) ).
    " with a filter and an order of the client on top
    items = send( method = `GET` url = |/odata/Items?{ mine }%20and%20itemNo%20eq%20%270001%27&$orderby=Order/customer| status = 403 ).
    seed( ).
    DATA(expanded) = send( method = `GET` url = |/odata/AllItems?{ mine }&$expand=Order| status = 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( expanded CS `ACME` AND NOT expanded CS `SECRET` ) ).
    expanded = send( method = `GET` url = |/odata/Orders?{ mine }&$expand=Items| status = 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( expanded CS `OWN` AND NOT expanded CS `HIDDEN` ) ).
    send( method = `GET` url = `/odata/AllItems(orderId=%27UT_R2%27,itemNo=%270001%27)/Order` status = 204 ).
  ENDMETHOD.

  METHOD queries_cannot_reach_in.
    send( method = `GET` url = `/odata/AllItems?$filter=Order/customer%20eq%20%27SECRET%27` status = 403 ).
    seed( ).
    send( method = `GET` url = `/odata/AllItems?$orderby=Order/customer` status = 403 ).
    seed( ).
    send( method = `GET` url = `/odata/AllItems?$apply=groupby((Order/customer))` status = 403 ).
    seed( ).
    send( method = `GET` url = `/odata/Orders?$filter=Items/any(i:i/product%20eq%20%27HIDDEN%27)` status = 403 ).
  ENDMETHOD.

  METHOD writes_to_other_rows.
    send( method = `PATCH` url = `/odata/Orders(%27UT_R1%27)` body = `{"customer":"NEW"}` status = 200 ).
    send( method = `PATCH` url = `/odata/Orders(%27UT_R2%27)` body = `{"customer":"NEW"}` status = 403 ).
    seed( ).
    send( method = `DELETE` url = `/odata/Orders(%27UT_R2%27)` status = 403 ).
    seed( ).
    send( method = `PATCH` url = `/odata/Items(orderId=%27UT_R2%27,itemNo=%270001%27)` body = `{"product":"X"}` status = 403 ).
    seed( ).
    send( method = `DELETE` url = `/odata/Orders(%27UT_R1%27)` status = 204 ).
  ENDMETHOD.

  METHOD operation_on_another_row.
    " without a handler the action of an own order is 501; of another one it is refused before that
    send( method = `POST` url = `/odata/Orders(%27UT_R1%27)/Touch` body = `{}` status = 501 ).
    seed( ).
    send( method = `POST` url = `/odata/Orders(%27UT_R2%27)/Touch` body = `{}` status = 403 ).
  ENDMETHOD.

  METHOD create_must_match.
    " customer is one of $user.customers, or the order is refused and not kept
    send( method = `POST` url = `/odata/Orders` body = `{"orderId":"UT_R3","customer":"ACME"}` status = 201 ).
    send( method = `POST` url = `/odata/Orders` body = `{"orderId":"UT_R4","customer":"O'Brien"}` status = 201 ).
    send( method = `POST` url = `/odata/Orders` body = `{"orderId":"UT_R5","customer":"ELSE"}` status = 403 ).
    SELECT COUNT( * ) FROM zr_acaptestorder WHERE orderId = `UT_R5` INTO @DATA(kept).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = kept ).
    " an upsert is a create
    seed( ).
    send( method = `POST` url = `/odata/ReadOnlyOrders` body = `{"orderId":"UT_R6"}` status = 403 ).
  ENDMETHOD.

  METHOD through_the_parent.
    send( method = `POST` url = `/odata/Orders(%27UT_R1%27)/Items` body = `{"itemNo":"0002"}` status = 201 ).
    send( method = `POST` url = `/odata/Orders(%27UT_R2%27)/Items` body = `{"itemNo":"0002"}` status = 403 ).
    seed( ).
    " a child of another order, written directly: refused by the condition of the child
    send( method = `POST` url = `/odata/Items` body = `{"orderId":"UT_R2","itemNo":"0003"}` status = 403 ).
  ENDMETHOD.

  METHOD role_without_condition.
    lcl_authority=>admin = abap_true.
    DATA(list) = send( method = `GET` url = |/odata/Orders?{ mine }| status = 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( list CS `UT_R1` AND list CS `UT_R2` ) ).
    send( method = `PATCH` url = `/odata/Orders(%27UT_R2%27)` body = `{"customer":"NEW"}` status = 200 ).
    send( method = `GET` url = |/odata/AllItems?{ mine }&$orderby=Order/customer| status = 200 ).
  ENDMETHOD.

  METHOD grants_and_user_values.
    DATA(access) = NEW zcl_acap_access( NEW lcl_authority( ) ).
    DATA(entity) = VALUE zif_acap_model=>ty_entity(
      name         = `E`
      fields       = VALUE #( ( name = `amount` prop = `amount` edm = `Edm.Int32` ) )
      restrictions = VALUE #( ( events = VALUE #( ( `APPROVE` ) ) condition = `createdBy eq $user` )
                              ( events = VALUE #( ( `WRITE` ) ) condition = `region in $user.nothing` )
                              ( events = VALUE #( ( `*` ) ) object = `zacap_admin` ) ) ).
    " an operation is granted by its name; on the collection there is no row, so the condition does not count
    cl_abap_unit_assert=>assert_equals(
      exp = |(createdBy eq '{ cl_abap_context_info=>get_user_technical_name( ) }')|
      act = access->condition( entity = entity event = `APPROVE` ) ).
    TRY.
        access->condition( entity = entity event = `APPROVE` static_only = abap_true ).
        cl_abap_unit_assert=>fail( `a grant with where cannot cover the collection` ).
      CATCH zcx_axp_http_error INTO DATA(refused).
        cl_abap_unit_assert=>assert_equals( exp = 403 act = refused->status ).
    ENDTRY.
    " a user without the attribute matches no row
    cl_abap_unit_assert=>assert_equals( exp = `((region eq null and region ne null))`
                                        act = access->condition( entity = entity event = `DELETE` ) ).
    " values of a number property are not quoted, anything else is dropped
    cl_abap_unit_assert=>assert_equals( exp = `(amount eq null and amount ne null)`
                                        act = access->resolve( entity = entity condition = `amount in $user.customers` ) ).
  ENDMETHOD.

  METHOD wrong_declarations.
    DATA(wrong) = VALUE string_table( ( `@restrict: [{ grant: 'PUBLISH' }]` )
                                      ( `@restrict: [{ grant: 'READ', where: (nope = 1) }]` )
                                      ( `@restrict: [{ grant: 'READ', where: (customer > $user.x) }]` )
                                      ( `@restrict: [{ grant: 'READ', where: (exists Items) }]` )
                                      ( `@restrict: [{ grant: 'READ', where: () }]` )
                                      ( `@restrict: [{ to: 'ZOBJ' }]` )
                                      ( `@restrict: [{ grant: 'READ', to: 'ZOBJ ACTVT=03' }]` )
                                      ( `@restrict: [{ grant: 'READ', when: 'x' }]` )
                                      ( `@restrict: []` )
                                      ( `@restrict: 'READ'` )
                                      ( `@restrict` ) ).
    LOOP AT wrong INTO DATA(line).
      TRY.
          zcl_acap_model=>build(
            declaration = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( line )
              ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ) )
            reader      = zcl_acap_meta_fake=>test_tables( ) ).
          cl_abap_unit_assert=>fail( line ).
        CATCH zcx_acap_declaration INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 2 act = error->line msg = line ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
