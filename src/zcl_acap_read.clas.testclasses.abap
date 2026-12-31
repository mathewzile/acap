CLASS ltc_read DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS teardown.
    METHODS top_zero FOR TESTING RAISING cx_static_check.
    METHODS entity_page_size FOR TESTING RAISING cx_static_check.
    METHODS paging_arithmetic FOR TESTING RAISING cx_static_check.
    METHODS guid_link FOR TESTING RAISING cx_static_check.
    METHODS expand_over_blocks FOR TESTING RAISING cx_static_check.
    METHODS expand_row_budget FOR TESTING RAISING cx_static_check.
    METHODS levels FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltc_read IMPLEMENTATION.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.


  METHOD top_zero.
    " no database access at all for $top=0
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(response) = NEW zcl_acap_read( )->read( service  = service
                                                 resource = VALUE #( entity = `Items` depth = 1 )
                                                 options  = VALUE #( has_top = abap_true top = 0 )
                                                 ieee754  = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = `{"@odata.context":"$metadata#Items","value":[]}` act = response-body ).
    cl_abap_unit_assert=>assert_equals( exp = `application/json;odata.metadata=minimal` act = response-content_type ).
  ENDMETHOD.


  METHOD entity_page_size.
    " @cds.query.limit: 2 on the entity: a page holds two rows (when the table has them), whatever the service default
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `@cds.query.limit: 2` )
                                                     ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = service-entities[ 1 ]-max_page_size ).
    DATA(response) = NEW zcl_acap_read( max_page_size = 1000 )->read( service  = service
                                                                       resource = VALUE #( entity = `Items` depth = 1 )
                                                                       options  = VALUE #( )
                                                                       ieee754  = abap_false ).
    cl_abap_unit_assert=>assert_true( xsdbool( count( val = response-body sub = `"orderId"` ) <= 2 ) ).
    SELECT COUNT( * ) FROM zr_acaptestitem INTO @DATA(rows).
    IF rows > 2.
      cl_abap_unit_assert=>assert_equals( exp = 2 act = count( val = response-body sub = `"orderId"` ) ).
      cl_abap_unit_assert=>assert_true( xsdbool( find( val = response-body sub = `"@odata.nextLink"` ) >= 0 ) ).
    ENDIF.
    " the client may ask for less, and is told so
    DATA(small) = NEW zcl_acap_read( max_page_size = 1000 )->read( service   = service
                                                                    resource  = VALUE #( entity = `Items` depth = 1 )
                                                                    options   = VALUE #( )
                                                                    ieee754   = abap_false
                                                                    page_size = 1 ).
    cl_abap_unit_assert=>assert_equals( exp = `odata.maxpagesize=1` act = small-applied ).
  ENDMETHOD.


  METHOD paging_arithmetic.
    " The page that follows a server-driven page asks for what is left of $top
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    " 5 rows wanted, 5 already delivered: nothing left, and no link
    DATA(response) = NEW zcl_acap_read( max_page_size = 2 )->read( service  = service
                                                   resource = VALUE #( entity = `Items` depth = 1 )
                                                   options  = VALUE #( has_top = abap_true top = 5 skiptoken = 5 )
                                                   ieee754  = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = `{"@odata.context":"$metadata#Items","value":[]}` act = response-body ).
  ENDMETHOD.


  METHOD guid_link.
    DATA tags TYPE STANDARD TABLE OF zr_acaptesttag WITH EMPTY KEY.
    tags = VALUE #( ( tagId = 'ABCDEF01000040008000123456789AB1' tagText = `UT_GUID` )
                    ( tagId = 'ABCDEF01000040008000123456789AB2' tagText = `UT_GUID` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptesttag` data = tags ).
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Tags as projection on zr_acaptesttag` ) ( `key tagId` ) ( `tagText` )
        ( `association Same : Tags[] on tagId = tagId` ) ) )
      reader      = NEW zcl_acap_meta_rtti( ) ).
    DATA(entity_tags) = service-entities[ name = `Tags` ].
    DATA(response) = NEW zcl_acap_read( )->read(
      service  = service
      resource = VALUE #( entity = `Tags` depth = 1 )
      options  = zcl_acap_url=>parse_query( query_string = `$filter=tagText eq 'UT_GUID'&$expand=Same` entity = entity_tags )
      ieee754  = abap_false ).
    " each tag finds itself over its GUID
    cl_abap_unit_assert=>assert_equals( exp = 2 act = count( val = response-body sub = `"Same":[{` ) ).
  ENDMETHOD.


  METHOD expand_over_blocks.
    " more parents than one block holds, over a link of two fields: every parent gets its own child
    DATA items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    DATA notes TYPE STANDARD TABLE OF zr_acaptestnote WITH EMPTY KEY.
    DO 1200 TIMES.
      APPEND VALUE #( orderId = `UT_BLOCKS` itemNo = sy-index ) TO items.
      APPEND VALUE #( orderId = `UT_BLOCKS` itemNo = sy-index noteNo = 1 ) TO notes.
    ENDDO.
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = items ).
    zcl_acap_mock=>insert( table = `zr_acaptestnote` data = notes ).
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
        ( `entity Notes as projection on zr_acaptestnote` ) ( `key orderId, itemNo, noteNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(entity_items) = service-entities[ name = `Items` ].
    DATA(response) = NEW zcl_acap_read( max_page_size = 2000 )->read(
      service  = service
      resource = VALUE #( entity = `Items` depth = 1 )
      options  = zcl_acap_url=>parse_query( query_string = `$filter=orderId eq 'UT_BLOCKS'&$expand=Notes` entity = entity_items )
      ieee754  = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = 1200 act = count( val = response-body sub = `"Notes":[{` ) ).
    DATA(counted) = NEW zcl_acap_read( max_page_size = 2000 )->read(
      service  = service
      resource = VALUE #( entity = `Items` depth = 1 )
      options  = zcl_acap_url=>parse_query( query_string = `$filter=orderId eq 'UT_BLOCKS'&$expand=Notes/$count` entity = entity_items )
      ieee754  = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = 1200 act = count( val = counted-body sub = `"Notes@odata.count":1` ) ).
  ENDMETHOD.


  METHOD expand_row_budget.
    DATA items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    orders = VALUE #( ( orderId = `UT_BUDGET` ) ).
    items = VALUE #( ( orderId = `UT_BUDGET` itemNo = 1 ) ( orderId = `UT_BUDGET` itemNo = 2 )
                     ( orderId = `UT_BUDGET` itemNo = 3 ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = items ).
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(entity_orders) = service-entities[ name = `Orders` ].
    DATA(options) = zcl_acap_url=>parse_query( query_string = `$filter=orderId eq 'UT_BUDGET'&$expand=Items($top=1)`
                                               entity = entity_orders ).
    DATA(resource) = VALUE zif_acap_url=>ty_resource( entity = `Orders` depth = 1 ).
    " $top inside the expand: the database hands over one of the three rows, and only that one counts
    DATA(response) = NEW zcl_acap_read( )->read( service = service resource = resource options = options ieee754 = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = count( val = response-body sub = `"itemNo"` ) ).
    NEW zcl_acap_read( max_expand_total = 2 )->read( service = service resource = resource options = options
                                                     ieee754 = abap_false ).
    DATA(all) = zcl_acap_url=>parse_query( query_string = `$filter=orderId eq 'UT_BUDGET'&$expand=Items`
                                           entity = entity_orders ).
    TRY.
        NEW zcl_acap_read( max_expand_total = 2 )->read( service = service resource = resource options = all
                                                         ieee754 = abap_false ).
        cl_abap_unit_assert=>fail( `3 rows are over a budget of 2` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
    ENDTRY.
  ENDMETHOD.


  METHOD levels.
    " an item that points at itself: each level is the same row again. One row, in case the table is empty
    DATA rows TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    rows = VALUE #( ( orderId = `UT_LEVELS` itemNo = '0001' ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = rows ).
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `association Same : Items on orderId = orderId, itemNo = itemNo` )
        ( `association Order : Orders on orderId = orderId` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(items) = service-entities[ name = `Items` ].
    DATA(read) = NEW zcl_acap_read( ).
    DATA(response) = read->read( service  = service
                                 resource = VALUE #( entity = `Items` depth = 1 )
                                 options  = zcl_acap_url=>parse_query( query_string = `$top=1&$expand=Same($levels=3)` entity = items )
                                 ieee754  = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = count( val = response-body sub = `"Same":{` ) ).
    LOOP AT VALUE string_table( ( `Same($levels=6)` ) ( `Same($levels=0)` ) ( `Same($levels=x)` ) ( `Order($levels=2)` )
                                ( `Same($levels=2;$expand=Same)` ) ) INTO DATA(expand).
      TRY.
          read->read( service  = service
                      resource = VALUE #( entity = `Items` depth = 1 )
                      options  = zcl_acap_url=>parse_query( query_string = `$top=1&$expand=` && expand entity = items )
                      ieee754  = abap_false ).
          cl_abap_unit_assert=>fail( |{ expand } should fail| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status msg = expand ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.


"! $top, $skip and $count inside $expand, which count per parent
CLASS ltc_per_parent DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    DATA service TYPE zif_acap_model=>ty_service.
    METHODS setup RAISING cx_static_check.
    METHODS teardown.
    METHODS top_and_skip FOR TESTING RAISING cx_static_check.
    METHODS counts FOR TESTING RAISING cx_static_check.
    METHODS sorted_by_others FOR TESTING RAISING cx_static_check.
    METHODS filtered_and_nested FOR TESTING RAISING cx_static_check.
    METHODS long_text FOR TESTING RAISING cx_static_check.
    METHODS body
      IMPORTING expand        TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   cx_static_check.
    "! The values of a property in the order they are shown, separated by commas
    METHODS shown
      IMPORTING expand        TYPE string
                property      TYPE string DEFAULT `itemNo`
      RETURNING VALUE(result) TYPE string
      RAISING   cx_static_check.
ENDCLASS.


CLASS ltc_per_parent IMPLEMENTATION.

  METHOD setup.
    service = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
        ( `association Order : Orders on orderId = orderId` )
        ( `entity Notes as projection on zr_acaptestnote` ) ( `key orderId, itemNo, noteNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    DATA items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    DATA notes TYPE STANDARD TABLE OF zr_acaptestnote WITH EMPTY KEY.
    orders = VALUE #( ( orderId = `UT_T1` customer = `b` ) ( orderId = `UT_T2` customer = `a` ) ).
    items = VALUE #( ( orderId = `UT_T1` itemNo = 1 quantity = 5 ) ( orderId = `UT_T1` itemNo = 2 quantity = 7 )
                     ( orderId = `UT_T1` itemNo = 3 quantity = 6 ) ( orderId = `UT_T2` itemNo = 1 quantity = 1 )
                     ( orderId = `UT_T2` itemNo = 2 quantity = 3 ) ( orderId = `UT_T2` itemNo = 3 quantity = 2 ) ).
    notes = VALUE #( ( orderId = `UT_T1` itemNo = 2 noteNo = 1 ) ( orderId = `UT_T1` itemNo = 2 noteNo = 2 )
                     ( orderId = `UT_T1` itemNo = 2 noteNo = 3 ) ( orderId = `UT_T1` itemNo = 3 noteNo = 1 )
                     ( orderId = `UT_T2` itemNo = 1 noteNo = 1 ) ( orderId = `UT_T2` itemNo = 1 noteNo = 2 ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = items ).
    zcl_acap_mock=>insert( table = `zr_acaptestnote` data = notes ).
  ENDMETHOD.


  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.


  METHOD body.
    DATA(entity) = service-entities[ name = `Orders` ].
    result = NEW zcl_acap_read( )->read(
      service  = service
      resource = VALUE #( entity = `Orders` depth = 1 )
      options  = zcl_acap_url=>parse_query(
                   query_string = `$filter=orderId eq 'UT_T1' or orderId eq 'UT_T2'&$expand=` && expand entity = entity )
      ieee754  = abap_false )-body.
  ENDMETHOD.


  METHOD shown.
    DATA(json) = body( expand ).
    FIND ALL OCCURRENCES OF PCRE `"` && property && `":"([0-9]+)"` IN json RESULTS DATA(found).
    LOOP AT found INTO DATA(hit).
      DATA(group) = hit-submatches[ 1 ].
      result = result && COND string( WHEN result IS NOT INITIAL THEN `,` )
            && substring( val = json off = group-offset len = group-length ).
    ENDLOOP.
  ENDMETHOD.


  METHOD top_and_skip.
    cl_abap_unit_assert=>assert_equals( exp = `0002,0003,0002,0003`
                                        act = shown( `Items($top=2;$orderby=quantity desc)` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `0002,0002` act = shown( `Items($skip=1;$top=1)` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `0003,0003` act = shown( `Items($skip=2)` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `0001,0002,0003,0001,0002,0003` act = shown( `Items($top=999999)` ) ).
  ENDMETHOD.


  METHOD counts.
    " the number of children before $top, also when none is shown
    DATA(one) = body( `Items($top=1;$count=true)` ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = count( val = one sub = `"Items@odata.count":3` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = count( val = one sub = `"itemNo"` ) ).
    DATA(none) = body( `Items($top=0;$count=true)` ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = count( val = none sub = `"Items@odata.count":3,"Items":[]` ) ).
  ENDMETHOD.


  METHOD sorted_by_others.
    cl_abap_unit_assert=>assert_equals( exp = `0003,0003`
                                        act = shown( `Items($orderby=Order/customer,itemNo desc;$top=1)` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `0002,0001`
                                        act = shown( `Items($orderby=Notes/$count desc;$top=1;$select=itemNo)` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `0002,0002`
                                        act = shown( `Items($compute=quantity mul 2 as dbl;$orderby=dbl desc;$top=1)` ) ).
  ENDMETHOD.


  METHOD filtered_and_nested.
    cl_abap_unit_assert=>assert_equals( exp = `0002,0001`
                                        act = shown( `Items($filter=Notes/any(n:n/noteNo eq '02');$top=1;$select=itemNo)` ) ).
    " a link of two fields, a level further down
    cl_abap_unit_assert=>assert_equals( exp = `03,01,02` act = shown( expand   = `Items($expand=Notes($top=1;$orderby=noteNo desc))`
                                                                       property = `noteNo` ) ).
  ENDMETHOD.


  METHOD long_text.
    DATA memos TYPE STANDARD TABLE OF zr_acaptestmemo WITH EMPTY KEY.
    memos = VALUE #( ( memoId = `UT_M1` body = `a long text` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestmemo` data = memos ).
    DATA(with_text) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Memos as projection on zr_acaptestmemo` ) ( `key memoId` )
        ( `association Same : Memos[] on memoId = memoId` ) ) )
      reader      = NEW zcl_acap_meta_rtti( ) ).
    DATA(entity) = with_text-entities[ 1 ].
    DATA(response) = NEW zcl_acap_read( )->read(
      service  = with_text
      resource = VALUE #( entity = `Memos` depth = 1 )
      options  = zcl_acap_url=>parse_query( query_string = `$filter=memoId eq 'UT_M1'&$expand=Same($top=1)` entity = entity )
      ieee754  = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = count( val = response-body sub = `"body":"a long text"` ) ).
  ENDMETHOD.

ENDCLASS.
