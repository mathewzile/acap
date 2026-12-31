CLASS ltc_url DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    DATA service TYPE zif_acap_model=>ty_service.
    METHODS setup RAISING cx_static_check.
    METHODS set_and_entity FOR TESTING RAISING cx_static_check.
    METHODS single_key FOR TESTING RAISING cx_static_check.
    METHODS quoted_key_text FOR TESTING RAISING cx_static_check.
    METHODS composite_key FOR TESTING RAISING cx_static_check.
    METHODS property_paths FOR TESTING RAISING cx_static_check.
    METHODS count_path FOR TESTING RAISING cx_static_check.
    METHODS encoded_path FOR TESTING RAISING cx_static_check.
    METHODS path_errors FOR TESTING RAISING cx_static_check.
    METHODS query_options FOR TESTING RAISING cx_static_check.
    METHODS query_decoding FOR TESTING RAISING cx_static_check.
    METHODS query_errors FOR TESTING RAISING cx_static_check.
    METHODS navigation FOR TESTING RAISING cx_static_check.
    METHODS expand_options FOR TESTING RAISING cx_static_check.
    METHODS paths_and_counts FOR TESTING RAISING cx_static_check.
    METHODS split_at_top FOR TESTING RAISING cx_static_check.
    METHODS version_401_and_402 FOR TESTING RAISING cx_static_check.
    METHODS operation_paths FOR TESTING RAISING cx_static_check.
    METHODS association_paths FOR TESTING RAISING cx_static_check.
    METHODS expand_star FOR TESTING RAISING cx_static_check.
    METHODS path_error
      IMPORTING path TYPE string expected_status TYPE i expected_text TYPE string.
    METHODS query_error
      IMPORTING query TYPE string expected_status TYPE i expected_text TYPE string.
ENDCLASS.


CLASS ltc_url IMPLEMENTATION.

  METHOD expand_star.
    " * is every navigation property, compositions first; an entity with none has nothing to expand
    DATA(items) = service-entities[ name = `Items` ].
    DATA(orders) = service-entities[ name = `Orders` ].
    DATA(notes) = service-entities[ name = `Notes` ].
    DATA(for_items) = zcl_acap_url=>parse_query( query_string = `$expand=*` entity = items ).
    cl_abap_unit_assert=>assert_equals( exp = `Notes Order` act = concat_lines_of( table = VALUE string_table(
      FOR one IN for_items-expand ( one-name ) ) sep = ` ` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( zcl_acap_url=>parse_query( query_string = `$expand=*` entity = orders )-expand ) ).
    cl_abap_unit_assert=>assert_initial( zcl_acap_url=>parse_query( query_string = `$expand=*` entity = notes )-expand ).
  ENDMETHOD.

  METHOD setup.
    service = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service Orders` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `association Order : Orders on orderId = orderId` )
        ( `composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
        ( `entity Notes as projection on zr_acaptestnote` ) ( `key orderId, itemNo, noteNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
  ENDMETHOD.


  METHOD association_paths.
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Items(orderId='A1',itemNo='0001')/Order` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = resource-entity ).
    cl_abap_unit_assert=>assert_equals( exp = `Order` act = resource-nav ).
    cl_abap_unit_assert=>assert_false( resource-nav_has_key ).
    " $expand and $select name it
    DATA(items) = service-entities[ name = `Items` ].
    DATA(options) = zcl_acap_url=>parse_query( query_string = `$expand=Order&$select=Order,itemNo` entity = items ).
    cl_abap_unit_assert=>assert_equals( exp = `Order` act = options-expand[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `itemno` ) ) act = options-select ).
    path_error( path = `/Items(orderId='A1',itemNo='0001')/Order('x')` expected_status = 400 expected_text = `*single entity*` ).
    path_error( path = `/Items(orderId='A1',itemNo='0001')/Order/$count` expected_status = 400 expected_text = `*whole collection*` ).
    path_error( path = `/Items(orderId='A1',itemNo='0001')/Order/name` expected_status = 501 expected_text = `*not implemented*` ).
  ENDMETHOD.


  METHOD operation_paths.
    service = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service Orders` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `action Approve on Orders (reason : String) returns Orders` )
        ( `function Count on Orders[] () returns Integer` )
        ( `function Total() returns Decimal` ) ( `action Ping()` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    " bound to an entity: the key stays in the resource
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Orders('A1')/Approve` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Approve` act = resource-operation ).
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = resource-entity ).
    cl_abap_unit_assert=>assert_equals( exp = `A1` act = resource-keys[ 1 ]-literal ).
    " the qualified name and the parentheses
    resource = zcl_acap_url=>parse_path( path = `/Orders('A1')/Orders.Approve()` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Approve` act = resource-operation ).
    " bound to the set
    resource = zcl_acap_url=>parse_path( path = `/Orders/Count()` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Count` act = resource-operation ).
    cl_abap_unit_assert=>assert_false( resource-has_key ).
    resource = zcl_acap_url=>parse_path( path = `/Orders/Orders.Count()` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Count` act = resource-operation ).
    cl_abap_unit_assert=>assert_false( resource-has_key ).
    " the key as a segment before an operation
    resource = zcl_acap_url=>parse_path( path = `/Orders/A1/Approve` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Approve` act = resource-operation ).
    cl_abap_unit_assert=>assert_equals( exp = `A1` act = resource-keys[ 1 ]-literal ).
    " unbound, with and without arguments
    resource = zcl_acap_url=>parse_path( path = `/Total()` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Total` act = resource-operation ).
    cl_abap_unit_assert=>assert_initial( resource-entity ).
    cl_abap_unit_assert=>assert_false( resource-has_key ).
    resource = zcl_acap_url=>parse_path( path = `/Orders.Total(a=1,b='x')` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `a=1,b='x'` act = resource-op_args ).
    resource = zcl_acap_url=>parse_path( path = `/Ping` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Ping` act = resource-operation ).
    " a set operation is not available on one entity, and the other way round
    path_error( path = `/Orders('A1')/Count()` expected_status = 404 expected_text = `*no property*` ).
    path_error( path = `/Orders/Approve` expected_status = 400 expected_text = `*cannot follow*` ).
    path_error( path = `/Total()/x` expected_status = 400 expected_text = `*cannot follow*` ).
    path_error( path = `/Orders('A1')/Approve/x` expected_status = 400 expected_text = `*cannot follow*` ).
  ENDMETHOD.


  METHOD set_and_entity.
    DATA(set) = zcl_acap_url=>parse_path( path = `/Orders` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = set-entity ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = set-has_key ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = set-depth ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = zcl_acap_url=>parse_path( path = `Items/` service = service )-entity ).
  ENDMETHOD.


  METHOD single_key.
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Orders('A1')` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = resource-has_key ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( resource-keys ) ).
    cl_abap_unit_assert=>assert_equals( exp = `orderid` act = resource-keys[ 1 ]-field ).
    cl_abap_unit_assert=>assert_equals( exp = `A1` act = resource-keys[ 1 ]-literal ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = resource-keys[ 1 ]-is_string ).
    " the key may be named
    resource = zcl_acap_url=>parse_path( path = `/Orders(orderId='A1')` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `A1` act = resource-keys[ 1 ]-literal ).
  ENDMETHOD.


  METHOD quoted_key_text.
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Orders('it''s, (odd) = ok')` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `it's, (odd) = ok` act = resource-keys[ 1 ]-literal ).
  ENDMETHOD.


  METHOD composite_key.
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Items(itemNo='0002',orderId='A1')` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( resource-keys ) ).
    cl_abap_unit_assert=>assert_equals( exp = `itemno` act = resource-keys[ 1 ]-field ).
    cl_abap_unit_assert=>assert_equals( exp = `orderid` act = resource-keys[ 2 ]-field ).
    resource = zcl_acap_url=>parse_path( path = `/Items(orderId='A1', itemNo = '0002')` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `0002` act = resource-keys[ field = `itemno` ]-literal ).
  ENDMETHOD.


  METHOD property_paths.
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Orders('A1')/customer` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `customer` act = resource-property ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = resource-depth ).
    resource = zcl_acap_url=>parse_path( path = `/Orders('A1')/orderId/$value` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `orderid` act = resource-property ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = resource-raw_value ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = resource-depth ).
  ENDMETHOD.


  METHOD count_path.
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Orders/$count` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = resource-count ).
    resource = zcl_acap_url=>parse_path( path = `/Orders/%24count` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = resource-count ).
  ENDMETHOD.


  METHOD encoded_path.
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Orders('a%2Fb%20c')` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `a/b c` act = resource-keys[ 1 ]-literal ).
    resource = zcl_acap_url=>parse_path( path = `/Orders(%27A1%27)` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `A1` act = resource-keys[ 1 ]-literal ).
  ENDMETHOD.


  METHOD path_error.
    TRY.
        zcl_acap_url=>parse_path( path = path service = service ).
        cl_abap_unit_assert=>fail( |{ path }: an error was expected| ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = expected_status act = error->status msg = path ).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = expected_text ).
    ENDTRY.
  ENDMETHOD.


  METHOD path_errors.
    path_error( path = `/Nope` expected_status = 404 expected_text = `*No resource Nope*` ).
    path_error( path = `/Orders('A1'` expected_status = 400 expected_text = `*not closed*` ).
    path_error( path = `/Orders()` expected_status = 400 expected_text = `*empty*` ).
    path_error( path = `/Orders('A1)` expected_status = 400 expected_text = `*quote*` ).
    path_error( path = `/Items('A1')` expected_status = 400 expected_text = `*2 key fields*` ).
    path_error( path = `/Items(orderId='A1')` expected_status = 400 expected_text = `*2 key fields*` ).
    path_error( path = `/Items(orderId='A1',orderId='B')` expected_status = 400 expected_text = `*twice*` ).
    path_error( path = `/Items(orderId='A1',product='x')` expected_status = 400 expected_text = `*not a key*` ).
    path_error( path = `/Orders('A1')/nope` expected_status = 404 expected_text = `*no property nope*` ).
    path_error( path = `/Orders('A1')/Items/more` expected_status = 501 expected_text = `*after a navigation*` ).
    path_error( path = `/Orders('A1')/Items('x')` expected_status = 400 expected_text = `*2 key fields*` ).
    path_error( path = `/Orders('A1')/Items/$count/x` expected_status = 400 expected_text = `*whole collection*` ).
    path_error( path = `/Orders('A1')/Items(orderId='A1',itemNo='1')/$count` expected_status = 400 expected_text = `*whole collection*` ).
    path_error( path = `/Orders/A1/customer/more` expected_status = 400 expected_text = `*cannot follow*` ).
    path_error( path = `/Orders('A1')/$count` expected_status = 400 expected_text = `*whole collection*` ).
    path_error( path = `/Orders/$value` expected_status = 400 expected_text = `*property*` ).
    path_error( path = `/Orders('A1')/customer/more` expected_status = 400 expected_text = `*cannot follow*` ).
  ENDMETHOD.


  METHOD query_options.
    DATA(entity) = service-entities[ name = `Orders` ].
    DATA(options) = zcl_acap_url=>parse_query(
      query_string = `$select=orderId,total&$orderby=total desc,customer&$top=20&$skip=5&$count=true&$skiptoken=10&x=1`
      entity       = entity ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ( `total` ) ) act = options-select ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( options-orderby ) ).
    cl_abap_unit_assert=>assert_equals( exp = `total` act = options-orderby[ 1 ]-field ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = options-orderby[ 1 ]-descending ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = options-orderby[ 2 ]-descending ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = options-has_top ).
    cl_abap_unit_assert=>assert_equals( exp = 20 act = options-top ).
    cl_abap_unit_assert=>assert_equals( exp = 5 act = options-skip ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = options-count ).
    cl_abap_unit_assert=>assert_equals( exp = 10 act = options-skiptoken ).
    " the next link keeps everything but the token
    cl_abap_unit_assert=>assert_equals( exp = `$select=orderId,total&$orderby=total desc,customer&$top=20&$skip=5&$count=true&x=1`
                                        act = options-link_base ).

    options = zcl_acap_url=>parse_query( query_string = `` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = options-has_top ).
    cl_abap_unit_assert=>assert_initial( options-select ).
    options = zcl_acap_url=>parse_query( query_string = `$top=0&$select=*&$count=false` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = options-has_top ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = options-top ).
    cl_abap_unit_assert=>assert_initial( options-select ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = options-count ).
  ENDMETHOD.


  METHOD query_decoding.
    DATA(entity) = service-entities[ name = `Orders` ].
    " the filter text is kept as decoded text, to be parsed where the entity is read
    cl_abap_unit_assert=>assert_equals(
      exp = `total gt 1 and customer eq 'a&b'`
      act = zcl_acap_url=>parse_query( query_string = `$filter=total%20gt%201+and+customer%20eq%20'a%26b'` entity = entity )-filter ).
    DATA(options) = zcl_acap_url=>parse_query( query_string = `$orderby=total%20desc&%24top=3&$select=orderId%2Ccustomer` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = options-orderby[ 1 ]-descending ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = options-top ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( options-select ) ).
    options = zcl_acap_url=>parse_query( query_string = `$orderby=total+desc` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = options-orderby[ 1 ]-descending ).
  ENDMETHOD.


  METHOD query_error.
    TRY.
        zcl_acap_url=>parse_query( query_string = query entity = service-entities[ name = `Orders` ] ).
        cl_abap_unit_assert=>fail( |{ query }: an error was expected| ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = expected_status act = error->status msg = query ).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = expected_text ).
    ENDTRY.
  ENDMETHOD.


  METHOD navigation.
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Orders('A1')/Items` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = resource-entity ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = resource-nav ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = resource-depth ).
    cl_abap_unit_assert=>assert_false( resource-nav_has_key ).
    resource = zcl_acap_url=>parse_path( path = `/Orders('A1')/Items/$count` service = service ).
    cl_abap_unit_assert=>assert_true( resource-count ).
    resource = zcl_acap_url=>parse_path( path = `/Orders('A1')/Items(orderId='A1',itemNo='0001')` service = service ).
    cl_abap_unit_assert=>assert_true( resource-nav_has_key ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( resource-nav_keys ) ).
  ENDMETHOD.


  METHOD expand_options.
    DATA(entity) = service-entities[ name = `Orders` ].
    DATA(options) = zcl_acap_url=>parse_query( query_string = `$expand=Items` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( options-expand ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = options-expand[ 1 ]-name ).
    options = zcl_acap_url=>parse_query( query_string = `$expand=Items($select=itemNo,product;$filter=quantity gt 1)&$select=orderId` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = `$select=itemNo,product;$filter=quantity gt 1` act = options-expand[ 1 ]-options ).
    options = zcl_acap_url=>parse_query( query_string = `$expand=*` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( options-expand ) ).
    " a navigation property in $select asks for the keys only
    options = zcl_acap_url=>parse_query( query_string = `$select=Items&$expand=Items` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ) act = options-select ).
    " nested options: $top, $skip, $count and $expand are read per parent; the rest is refused
    DATA(child) = service-entities[ name = `Items` ].
    DATA(inner) = zcl_acap_url=>parse_query( query_string = `$top=1&$skip=1&$count=true&$expand=Notes` entity = child nested = abap_true ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = inner-top ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( inner-expand ) ).
    TRY.
        zcl_acap_url=>parse_query( query_string = `$skiptoken=1` entity = child nested = abap_true ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 501 act = error->status ).
    ENDTRY.
  ENDMETHOD.


  METHOD version_401_and_402.
    DATA(entity) = service-entities[ name = `Orders` ].
    " 4.01: options without $ and in any case; before that they are custom options or unknown
    DATA(options) = zcl_acap_url=>parse_query( query_string = `top=5&Select=orderId&$SKIP=2&x=1` entity = entity odata_401 = abap_true ).
    cl_abap_unit_assert=>assert_equals( exp = 5 act = options-top ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = options-skip ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ) act = options-select ).
    options = zcl_acap_url=>parse_query( query_string = `top=5` entity = entity ).
    cl_abap_unit_assert=>assert_false( options-has_top ).
    query_error( query = `$TOP=5` expected_status = 400 expected_text = `*Unknown*` ).
    " 4.02: $key and an empty $expand
    options = zcl_acap_url=>parse_query( query_string = `$select=$key,customer&$expand=` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ( `customer` ) ) act = options-select ).
    cl_abap_unit_assert=>assert_initial( options-expand ).
    " key as segment
    DATA(resource) = zcl_acap_url=>parse_path( path = `/Orders/A1/Items` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `A1` act = resource-keys[ 1 ]-literal ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = resource-nav ).
    resource = zcl_acap_url=>parse_path( path = `/Items/A%2F1/0002` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( resource-keys ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A/1` act = resource-keys[ 1 ]-literal ).
    cl_abap_unit_assert=>assert_equals( exp = `0002` act = resource-keys[ 2 ]-literal ).
    resource = zcl_acap_url=>parse_path( path = `/Orders/$count` service = service ).
    cl_abap_unit_assert=>assert_true( resource-count ).
    resource = zcl_acap_url=>parse_path( path = `/Orders/it's` service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `it's` act = resource-keys[ 1 ]-literal ).
    TRY.
        zcl_acap_url=>parse_path( path = `/Items/A1` service = service ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
    ENDTRY.
  ENDMETHOD.


  METHOD paths_and_counts.
    DATA(orders) = service-entities[ name = `Orders` ].
    DATA(items) = service-entities[ name = `Items` ].
    " the number of children, and associations several levels deep
    DATA(by_count) = zcl_acap_url=>parse_query( query_string = `$orderby=Items/$count desc,customer` entity = orders service = service ).
    cl_abap_unit_assert=>assert_equals( exp = `Items/$count()` act = by_count-entity-fields[ name = by_count-orderby[ 1 ]-field ]-title ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `Items` ) ) act = by_count-targets ).
    cl_abap_unit_assert=>assert_true( by_count-orderby[ 1 ]-descending ).
    cl_abap_unit_assert=>assert_equals( exp = `customer` act = by_count-orderby[ 2 ]-field ).
    DATA(deep) = zcl_acap_url=>parse_query( query_string = `$orderby=Order/Items/$count,Order/customer` entity = items service = service ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `Orders` ) ( `Items` ) ) act = deep-targets ).
    cl_abap_unit_assert=>assert_initial( deep-orderby[ 1 ]-via ).
    cl_abap_unit_assert=>assert_equals( exp = `Order` act = deep-orderby[ 2 ]-via ).
    cl_abap_unit_assert=>assert_equals( exp = `customer` act = deep-orderby[ 2 ]-field ).
    " $expand with $count and $ref
    DATA(expand) = zcl_acap_url=>parse_query( query_string = `$expand=Items/$count` entity = orders ).
    cl_abap_unit_assert=>assert_equals( exp = 'C' act = expand-expand[ 1 ]-kind ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = expand-expand[ 1 ]-name ).
    DATA(ref) = zcl_acap_url=>parse_query( query_string = `$expand=Items/$ref` entity = orders ).
    cl_abap_unit_assert=>assert_equals( exp = 'R' act = ref-expand[ 1 ]-kind ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = ref-expand[ 1 ]-name ).
    DATA(to_one) = zcl_acap_url=>parse_query( query_string = `$expand=Order/$ref` entity = items ).
    cl_abap_unit_assert=>assert_equals( exp = 'R' act = to_one-expand[ 1 ]-kind ).
  ENDMETHOD.


  METHOD split_at_top.
    " JSON in a parameter, and a search phrase with an escaped quote
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE string_table( ( `a=[{"x":"p,]q","y":1},{"x":2}]` ) ( `search("1, \" ) 2")` ) ( `b` ) )
      act = zcl_acap_url=>split_top( text = `a=[{"x":"p,]q","y":1},{"x":2}],search("1, \" ) 2"),b` separator = `,` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE string_table( ( `a` ) ( `b(c,d)` ) ( `e='x,y'` ) )
      act = zcl_acap_url=>split_top( text = `a,b(c,d),e='x,y'` separator = `,` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE string_table( ( `$select=a,b` ) ( `$filter=x eq 'a;b'` ) )
      act = zcl_acap_url=>split_top( text = `$select=a,b;$filter=x eq 'a;b'` separator = `;` ) ).
  ENDMETHOD.


  METHOD query_errors.
    query_error( query = `$top=-1` expected_status = 400 expected_text = `*$top*` ).
    query_error( query = `$top=abc` expected_status = 400 expected_text = `*$top*` ).
    query_error( query = `$skip=1.5` expected_status = 400 expected_text = `*$skip*` ).
    query_error( query = `$skiptoken=x` expected_status = 400 expected_text = `*$skiptoken*` ).
    query_error( query = `$count=yes` expected_status = 400 expected_text = `*$count*` ).
    query_error( query = `$select=nope` expected_status = 400 expected_text = `*no property nope*` ).
    query_error( query = `$orderby=nope` expected_status = 400 expected_text = `*no property nope*` ).
    query_error( query = `$orderby=total sideways` expected_status = 400 expected_text = `*sideways*` ).
    query_error( query = `$orderby=total desc extra` expected_status = 400 expected_text = `*$orderby*` ).
    query_error( query = `$foo=1` expected_status = 400 expected_text = `*Unknown*$foo*` ).
    query_error( query = `$filter=` expected_status = 400 expected_text = `*$filter*` ).
    query_error( query = `$search=` expected_status = 400 expected_text = `*$search*` ).
    query_error( query = `$compute=x` expected_status = 400 expected_text = `*$compute*` ).
    query_error( query = `$apply=` expected_status = 400 expected_text = `*$apply*` ).
    query_error( query = `$levels=2` expected_status = 400 expected_text = `*$levels*` ).
    query_error( query = `$expand=Nope` expected_status = 400 expected_text = `*no navigation property Nope*` ).
    query_error( query = `$expand=Items,Items` expected_status = 400 expected_text = `*twice*` ).
    query_error( query = `$expand=Items,` expected_status = 400 expected_text = `*empty*` ).
    query_error( query = `$expand=Items(` expected_status = 400 expected_text = `*not closed*` ).
    query_error( query = `$expand=Items/x` expected_status = 400 expected_text = `*complex properties*` ).
    query_error( query = `$expand=Items/Notes/$count` expected_status = 400 expected_text = `*complex properties*` ).
    query_error( query = `$expand=Nope/$ref` expected_status = 400 expected_text = `*no navigation property Nope*` ).
    query_error( query = `$orderby=Nope/$count` expected_status = 400 expected_text = `*no collection Nope*` ).
    query_error( query = `$orderby=$count` expected_status = 400 expected_text = `*no property*` ).
    query_error( query = `$format=xml` expected_status = 406 expected_text = `*xml*` ).
  ENDMETHOD.

ENDCLASS.
