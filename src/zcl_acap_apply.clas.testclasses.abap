"! The rows come from the test items; the checks compare one result with another, not with fixed numbers
CLASS ltc_apply DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    DATA service TYPE zif_acap_model=>ty_service.
    METHODS setup RAISING cx_static_check.
    METHODS teardown.
    METHODS groups_add_up FOR TESTING RAISING cx_static_check.
    METHODS rollup_and_concat FOR TESTING RAISING cx_static_check.
    METHODS per_group FOR TESTING RAISING cx_static_check.
    METHODS filter_after FOR TESTING RAISING cx_static_check.
    METHODS errors FOR TESTING.
    "! aggregate( field ) without a method, and amounts with a currency
    METHODS default_aggregates FOR TESTING RAISING cx_static_check.
    "! date( ), rounding and two computed texts, run on the database
    METHODS expressions FOR TESTING RAISING cx_static_check.
    METHODS nested_and_limits FOR TESTING RAISING cx_static_check.
    METHODS running_sums FOR TESTING RAISING cx_static_check.
    METHODS later_steps FOR TESTING RAISING cx_static_check.
    "! from in aggregate( ), and several rollup( )
    METHODS several_steps FOR TESTING RAISING cx_static_check.
    METHODS joins FOR TESTING RAISING cx_static_check.
    METHODS run
      IMPORTING apply         TYPE string
                entity        TYPE string DEFAULT `Items`
      RETURNING VALUE(result) TYPE zcl_acap_apply=>ty_result
      RAISING   zcx_axp_http_error.
    "! The sum of the property over all rows that have it
    METHODS total
      IMPORTING result       TYPE zcl_acap_apply=>ty_result
                name         TYPE string
      RETURNING VALUE(value) TYPE decfloat34.
    METHODS expect
      IMPORTING apply  TYPE string
                status TYPE i.
ENDCLASS.


CLASS ltc_apply IMPLEMENTATION.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.


  METHOD setup.
    " the tables may be empty: two products with two items each, rolled back afterwards
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    orders = VALUE #( ( orderId = `UT_APPLY` customer = `ut` createdAt = utclong_current( ) ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    " priced high, so that on a filled table they are not the smallest groups (bottompercent)
    DATA items TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    items = VALUE #( orderId = `UT_APPLY`
                     ( itemNo = '0001' product = `UT_PRODUCT_1` quantity = 1 price = '1000.00' )
                     ( itemNo = '0002' product = `UT_PRODUCT_1` quantity = 2 price = '2000.00' )
                     ( itemNo = '0003' product = `UT_PRODUCT_2` quantity = 3 price = '3000.00' )
                     ( itemNo = '0004' product = `UT_PRODUCT_2` quantity = 4 price = '4000.00' ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestitem` data = items ).
    service = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ( `createdAt` )
        ( `association Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `association Order : Orders on orderId = orderId` )
        " product stands for a currency: two of them, with two rows each
        ( `@Aggregation.ApplySupported` )
        ( `entity Sales as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `price @Measures.ISOCurrency: product @Aggregation.default: #SUM` )
        ( `quantity @Aggregation.default: #AVG` )
        ( `entity Lines as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `association Sale : Sales on orderId = orderId, itemNo = itemNo` ) ) )
      reader      = NEW zcl_acap_meta_rtti( ) ).
  ENDMETHOD.


  METHOD default_aggregates.
    DATA(own) = `filter(orderId eq 'UT_APPLY')/`.
    DATA(groups) = run( entity = `Sales` apply = own && `groupby((product),aggregate(price,quantity))` ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = groups-total ).
    cl_abap_unit_assert=>assert_equals( exp = 10000 act = total( result = groups name = `price` ) ).
    " the averages 1.5 and 3.5
    cl_abap_unit_assert=>assert_equals( exp = 5 act = total( result = groups name = `quantity` ) ).
    " of an Int32: a JSON number also with IEEE754Compatible=true, else a user interface shows nothing
    cl_abap_unit_assert=>assert_equals( exp = `Edm.Double` act = groups-shapes[ 1 ][ name = `quantity` ]-edm ).
    " steps after it work with the number
    cl_abap_unit_assert=>assert_equals(
      exp = 1 act = run( entity = `Sales` apply = own && `groupby((product),aggregate(quantity))/filter(quantity gt 2)` )-total ).
    " two currencies: no total and no currency; one: both
    DATA(mixed) = run( entity = `Sales` apply = own && `aggregate(price,product)` ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = mixed-total ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = total( result = mixed name = `price` ) ).
    DATA(one) = run( entity = `Sales` apply = own && `filter(product eq 'UT_PRODUCT_1')/aggregate(price as p,product)` ).
    cl_abap_unit_assert=>assert_equals( exp = 3000 act = total( result = one name = `p` ) ).
    DATA(slot) = one-shapes[ 1 ][ name = `product` ]-slot.
    ASSIGN one-rows[ 1 ]-(slot) TO FIELD-SYMBOL(<currency>).
    cl_abap_unit_assert=>assert_equals( exp = `UT_PRODUCT_1` act = condense( CONV string( <currency> ) ) ).
    " with a method in the request it is the same, and over an association too
    cl_abap_unit_assert=>assert_equals(
      exp = 0 act = total( result = run( entity = `Sales` apply = own && `aggregate(price with sum as s)` ) name = `s` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 0 act = total( result = run( entity = `Lines` apply = own && `aggregate(Sale/price with sum as s)` ) name = `s` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 10000
      act = total( result = run( entity = `Lines` apply = own && `groupby((product),aggregate(Sale/price with sum as s))` ) name = `s` ) ).
    " sums of sums keep the rule; without the currency nobody could tell
    cl_abap_unit_assert=>assert_equals(
      exp = 0
      act = total( result = run( entity = `Sales` apply = own && `groupby((itemNo,product),aggregate(price))/aggregate(price)` ) name = `price` ) ).
    LOOP AT VALUE string_table( ( `groupby((itemNo),aggregate(price))/aggregate(price)` )
                                ( `groupby((product),aggregate(quantity))/aggregate(quantity)` )
                                ( `aggregate(itemNo)` ) ( `aggregate(price with nothing as x)` ) ) INTO DATA(wrong).
      TRY.
          run( entity = `Sales` apply = wrong ).
          cl_abap_unit_assert=>fail( |{ wrong }: an error was expected| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status msg = wrong ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.


  METHOD run.
    result = NEW zcl_acap_apply( service = service entity = service-entities[ name = entity ]
                                 access = NEW zcl_acap_access( ) )->run( VALUE #( apply = apply take = 1000 count = abap_true ) ).
  ENDMETHOD.


  METHOD total.
    LOOP AT result-rows INTO DATA(row).
      READ TABLE result-shapes[ row-xset ] INTO DATA(column) WITH KEY name = name.
      IF sy-subrc = 0.
        ASSIGN COMPONENT column-slot OF STRUCTURE row TO FIELD-SYMBOL(<value>).
        value = value + <value>.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD expect.
    TRY.
        run( apply ).
        cl_abap_unit_assert=>fail( |{ apply }: an error was expected| ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = status act = error->status msg = apply ).
    ENDTRY.
  ENDMETHOD.


  METHOD groups_add_up.
    DATA(whole) = total( result = run( `aggregate(quantity with sum as q)` ) name = `q` ).
    DATA(grouped) = run( `groupby((product),aggregate(quantity with sum as q))` ).
    cl_abap_unit_assert=>assert_equals( exp = whole act = total( result = grouped name = `q` ) ).
    " a second aggregation on the result of the first
    cl_abap_unit_assert=>assert_equals(
      exp = whole
      act = total( result = run( `groupby((product),aggregate(quantity with sum as q))/aggregate(q with sum as s)` ) name = `s` ) ).
    " through an association
    cl_abap_unit_assert=>assert_equals(
      exp = whole
      act = total( result = run( `groupby((Order/customer),aggregate(quantity with sum as q))` ) name = `q` ) ).
  ENDMETHOD.


  METHOD rollup_and_concat.
    DATA(whole) = total( result = run( `aggregate(quantity with sum as q)` ) name = `q` ).
    DATA(groups) = run( `groupby((product))` )-total.
    " the groups and the grand total
    DATA(rolled) = run( `groupby((rollup($all,product)),aggregate(quantity with sum as q))` ).
    cl_abap_unit_assert=>assert_equals( exp = groups + 1 act = rolled-total ).
    cl_abap_unit_assert=>assert_equals( exp = whole * 2 act = total( result = rolled name = `q` ) ).
    DATA(both) = run( `concat(groupby((product),aggregate(quantity with sum as q)),aggregate(quantity with sum as q))` ).
    cl_abap_unit_assert=>assert_equals( exp = groups + 1 act = both-total ).
    cl_abap_unit_assert=>assert_equals( exp = whole * 2 act = total( result = both name = `q` ) ).
  ENDMETHOD.


  METHOD per_group.
    DATA(groups) = run( `groupby((product))` )-total.
    DATA(best) = run( `groupby((product),topcount(1,quantity))` ).
    cl_abap_unit_assert=>assert_equals( exp = groups act = best-total ).
    cl_abap_unit_assert=>assert_true( best-aggregated ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = run( `topcount(3,price mul quantity)` )-total ).
  ENDMETHOD.


  METHOD filter_after.
    DATA(all) = run( `groupby((product),aggregate(quantity with sum as q))` ).
    DATA(none) = run( `groupby((product),aggregate(quantity with sum as q))/filter(q lt 0)` ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = none-total ).
    DATA(some) = run( `groupby((product),aggregate(quantity with sum as q))/filter(q ge 0)` ).
    cl_abap_unit_assert=>assert_equals( exp = all-total act = some-total ).
  ENDMETHOD.


  METHOD nested_and_limits.
    DATA(groups) = run( `groupby((product))` )-total.
    " a concat( ) inside a concat( )
    DATA(nested) = run( `concat(concat(groupby((product)),aggregate(quantity with sum as q)),aggregate(quantity with sum as q))` ).
    cl_abap_unit_assert=>assert_equals( exp = groups + 2 act = nested-total ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( nested-shapes ) ).
    " the second row of each group only
    cl_abap_unit_assert=>assert_equals( exp = groups act = run( `groupby((product),skip(1)/top(1))` )-total ).
    DATA(rest) = run( `groupby((product))/skip(1)` ).
    cl_abap_unit_assert=>assert_equals( exp = groups - 1 act = rest-total ).
  ENDMETHOD.


  METHOD running_sums.
    DATA(groups) = run( `groupby((product),aggregate(quantity with sum as q))` )-total.
    cl_abap_unit_assert=>assert_equals(
      exp = groups
      act = run( `groupby((product),aggregate(quantity with sum as q))/toppercent(100,q)` )-total ).
    cl_abap_unit_assert=>assert_equals(
      exp = 1
      act = run( `groupby((product),aggregate(quantity with sum as q))/topsum(1,q)` )-total ).
    cl_abap_unit_assert=>assert_equals(
      exp = 1
      act = run( `groupby((product),aggregate(price with sum as s))/bottompercent(0.001,s)` )-total ).
    expect( apply = `topsum(5,product)` status = 400 ).
  ENDMETHOD.


  METHOD later_steps.
    " time stamps are compared and sorted after an aggregation too
    DATA(all) = run( `groupby((Order/createdAt),aggregate($count as n))` ).
    DATA(late) = run( `groupby((Order/createdAt),aggregate($count as n))/filter(Order/createdAt gt 2000-01-01T00:00:00Z)` ).
    cl_abap_unit_assert=>assert_equals( exp = all-total act = late-total ).
    " no rows: an aggregate still gives one
    cl_abap_unit_assert=>assert_equals( exp = 1 act = run( `filter(quantity lt 0)/aggregate($count as n)` )-total ).
  ENDMETHOD.


  METHOD expressions.
    DATA(all) = run( `identity` )-total.
    cl_abap_unit_assert=>assert_equals(
      exp = all
      act = run( `filter(date(Order/createdAt) gt 2000-01-01 and concat(product,product) eq concat(product,product))` )-total ).
    cl_abap_unit_assert=>assert_equals(
      exp = 0
      act = run( `filter(date(Order/createdAt) lt 2000-01-01 or round(price) lt 0)` )-total ).
  ENDMETHOD.


  METHOD errors.
    expect( apply = `nonsense(1)` status = 400 ).
    expect( apply = `aggregate(product with sum as x)` status = 400 ).
    expect( apply = `aggregate(Total)` status = 400 ).
    expect( apply = `aggregate(nothing with sum as x)` status = 400 ).
    expect( apply = `groupby(product)` status = 400 ).
    expect( apply = `concat(identity)` status = 400 ).
    expect( apply = `topcount(x,price)` status = 400 ).
    expect( apply = `groupby((product),aggregate(price with sum as x from product with average))` status = 400 ).
    expect( apply = `nest(identity)` status = 501 ).
  ENDMETHOD.


  METHOD several_steps.
    DATA(own) = `filter(orderId eq 'UT_APPLY')/`.
    " the products have 3000 and 7000
    cl_abap_unit_assert=>assert_equals(
      exp = 5000 act = total( result = run( own && `aggregate(price with sum as x from product with average)` ) name = `x` ) ).
    DATA(both) = run( own && `aggregate(price with sum as x from product with max,quantity with sum as q,price with max as m from Order/customer with sum)` ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = both-total ).
    cl_abap_unit_assert=>assert_equals( exp = 7000 act = total( result = both name = `x` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 10 act = total( result = both name = `q` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 4000 act = total( result = both name = `m` ) ).
    " by product: the largest price of each item, added up
    DATA(grouped) = run( own && `groupby((product),aggregate($count as n,price with max as x from itemNo with sum))` ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = grouped-total ).
    cl_abap_unit_assert=>assert_equals( exp = 10000 act = total( result = grouped name = `x` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 4 act = total( result = grouped name = `n` ) ).
    " two rollups: 4 pairs and 2 products, 4 items and the whole
    DATA(cube) = run( own && `groupby((rollup($all,product),rollup($all,itemNo)),aggregate(quantity with sum as q))` ).
    cl_abap_unit_assert=>assert_equals( exp = 11 act = cube-total ).
    cl_abap_unit_assert=>assert_equals( exp = 40 act = total( result = cube name = `q` ) ).
  ENDMETHOD.


  METHOD joins.
    DATA(own) = `filter(orderId eq 'UT_APPLY')/`.
    DATA(pairs) = run( entity = `Orders` apply = own && `join(Items as I)` ).
    cl_abap_unit_assert=>assert_equals( exp = 4 act = pairs-total ).
    cl_abap_unit_assert=>assert_equals( exp = 10 act = total( result = pairs name = `I/quantity` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 7 act = total(
      result = run( entity = `Orders` apply = own && `join(Items as I)/filter(I/product eq 'UT_PRODUCT_2')/groupby((I/product),aggregate(I/quantity with sum as q))` )
      name = `q` ) ).
    " for each order: the dearest item only; the sum of all
    cl_abap_unit_assert=>assert_equals( exp = 4000 act = total(
      result = run( entity = `Orders` apply = own && `join(Items as I,topcount(1,price))` ) name = `I/price` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 10000 act = total(
      result = run( entity = `Orders` apply = own && `join(Items as I,aggregate(price with sum as s))/filter(I/s gt 1)` ) name = `I/s` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = run( entity = `Orders` apply = own && `join(Items as I,filter(quantity gt 9))` )-total ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = run( entity = `Orders` apply = own && `outerjoin(Items as I,filter(quantity gt 9))` )-total ).
    cl_abap_unit_assert=>assert_equals( exp = 4 act = run( apply = own && `join(Order as O)/filter(O/customer eq 'ut')` )-total ).
    LOOP AT VALUE string_table( ( `join(Items)` ) ( `join(Nope as N)` ) ( `join(Items as orderId)` ) ( `aggregate(Items/quantity with sum as q)` )
                                ( `aggregate($count as n)/join(Items as I)` ) ) INTO DATA(wrong).
      TRY.
          run( entity = `Orders` apply = wrong ).
          cl_abap_unit_assert=>fail( |{ wrong }: an error was expected| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status msg = wrong ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.


"! The tree  A ( B ( D E ) C )  F ( G )  in the test orders: orderId is UT_T and the letter, customer the parent
CLASS ltc_tree DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    CONSTANTS nodes TYPE string VALUE `($root/Orders,OrdersHierarchy,orderId,`.
    CONSTANTS ut TYPE string VALUE `filter(startswith(orderId,'UT_T'))`.
    DATA service TYPE zif_acap_model=>ty_service.
    METHODS setup RAISING cx_static_check.
    METHODS teardown.
    METHODS top_levels FOR TESTING RAISING cx_static_check.
    METHODS expand_levels FOR TESTING RAISING cx_static_check.
    METHODS ancestors FOR TESTING RAISING cx_static_check.
    METHODS descendants FOR TESTING RAISING cx_static_check.
    METHODS traverse FOR TESTING RAISING cx_static_check.
    METHODS steps_together FOR TESTING RAISING cx_static_check.
    METHODS errors FOR TESTING.
    METHODS top
      IMPORTING more          TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string.
    "! Letter, rank, nodes below, distance and first letter of the state of each row, in the order of the rows
    METHODS rows
      IMPORTING apply         TYPE string
                entity        TYPE string DEFAULT `Orders`
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! Rows that @restrict hides are no part of the tree
    METHODS hidden_rows FOR TESTING RAISING cx_static_check.
    METHODS numbers_and_uuids FOR TESTING RAISING cx_static_check.
    METHODS rings_and_orphans FOR TESTING RAISING cx_static_check.
    METHODS needs_association FOR TESTING RAISING cx_static_check.
    "! The drafts of the user take the places of their active entities; moved and new ones change the tree
    METHODS with_drafts FOR TESTING RAISING cx_static_check.
    METHODS below_a_parent FOR TESTING RAISING cx_static_check.
    METHODS put_draft
      IMPORTING id     TYPE zacap_tst_ord_d-orderid
                parent TYPE zacap_tst_ord_d-customer OPTIONAL
                active TYPE abap_bool DEFAULT abap_true.
    METHODS expect
      IMPORTING apply  TYPE string
                status TYPE i.
ENDCLASS.


CLASS ltc_tree IMPLEMENTATION.

  METHOD setup.
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    orders = VALUE #( createdAt = utclong_current( )
                      ( orderId = `UT_TA` ) ( orderId = `UT_TB` customer = `UT_TA` ) ( orderId = `UT_TC` customer = `UT_TA` )
                      ( orderId = `UT_TD` customer = `UT_TB` ) ( orderId = `UT_TE` customer = `UT_TB` )
                      ( orderId = `UT_TF` ) ( orderId = `UT_TG` customer = `UT_TF` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    service = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `@hierarchy` ) ( `@cds.search: { orderId }` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ( `createdAt` )
        ( `association Parent : Orders on customer = orderId` )
        ( `association Children : Orders[] on orderId = customer` )
        ( `entity Plain as projection on zr_acaptestorder` ) ( `key orderId` ) ( `createdAt` )
        ( `@hierarchy` ) ( `@restrict: [{ grant: 'READ', where: (orderId <> 'UT_TB') }]` )
        ( `entity Mine as projection on zr_acaptestorder` ) ( `key orderId` ) ( `createdAt` )
        ( `association Parent : Mine on customer = orderId` ) ) )
      reader      = NEW zcl_acap_meta_rtti( ) ).
  ENDMETHOD.


  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.


  METHOD top.
    result = |com.sap.vocabularies.Hierarchy.v1.TopLevels(HierarchyNodes=$root/Orders,HierarchyQualifier='OrdersHierarchy',NodeProperty='orderId'{ more })|.
  ENDMETHOD.


  METHOD rows.
    DATA(found) = NEW zcl_acap_apply( service = service entity = service-entities[ name = entity ]
                                      access = NEW zcl_acap_access( ) )->run( VALUE #( apply = apply take = 1000 count = abap_true ) ).
    LOOP AT found-rows INTO DATA(row).
      DATA(text) = ``.
      LOOP AT VALUE string_table( ( `orderId` ) ( `LimitedRank` ) ( `LimitedDescendantCount` ) ( `DistanceFromRoot` ) ( `DrillState` ) ) INTO DATA(name).
        DATA(at) = sy-tabix.
        READ TABLE found-shapes[ row-xset ] INTO DATA(column) WITH KEY name = name.
        CHECK sy-subrc = 0.
        ASSIGN COMPONENT column-slot OF STRUCTURE row TO FIELD-SYMBOL(<value>).
        text = text && SWITCH string( at WHEN 1 THEN substring( val = |{ <value> }| off = 4 )
                                         WHEN 5 THEN substring( val = |{ <value> }| len = 1 )
                                         ELSE |{ CONV i( <value> ) }| ).
      ENDLOOP.
      result = condense( |{ result } { text }| ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = lines( found-rows ) act = found-total ).
  ENDMETHOD.


  METHOD expect.
    TRY.
        rows( apply ).
        cl_abap_unit_assert=>fail( |{ apply }: an error was expected| ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = status act = error->status msg = apply ).
    ENDTRY.
  ENDMETHOD.


  METHOD hidden_rows.
    " D is below B, which the user may not see: a root of its own
    cl_abap_unit_assert=>assert_equals( exp = `D000l` act = rows( entity = `Mine`
      apply = `ancestors($root/Mine,MineHierarchy,orderId,filter(orderId eq 'UT_TD'),keep start)` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A010e C101l` act = rows( entity = `Mine`
      apply = `filter(startswith(orderId,'UT_T'))/descendants($root/Mine,MineHierarchy,orderId,filter(orderId eq 'UT_TA'),keep start)` ) ).
  ENDMETHOD.


  METHOD numbers_and_uuids.
    " 101 ( 102 ( 103 ) ) by both keys. The field parent_id has the name of a column that HIERARCHY adds
    DATA nodes TYPE STANDARD TABLE OF zr_acaptesttree WITH EMPTY KEY.
    nodes = VALUE #( ( id = '000102030405060708090A0B0C0D0E01' nodeno = 101 )
                     ( id = '000102030405060708090A0B0C0D0E02' nodeno = 102 upno = 101 parent_id = '000102030405060708090A0B0C0D0E01' )
                     ( id = '000102030405060708090A0B0C0D0E03' nodeno = 103 upno = 102 parent_id = '000102030405060708090A0B0C0D0E02' ) ).
    zcl_acap_mock=>insert( table = `zr_acaptesttree` data = nodes ).
    DATA(typed) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `@hierarchy` ) ( `entity T as projection on zr_acaptesttree` )
                                                     ( `key id` ) ( `association Parent : T on parent_id = id` ) ) )
      reader      = NEW zcl_acap_meta_rtti( ) ).
    DATA(entity) = typed-entities[ 1 ].
    DATA(call) = `com.sap.vocabularies.Hierarchy.v1.TopLevels(HierarchyNodes=$root/T,HierarchyQualifier='THierarchy',`.
    DATA(uuids) = NEW zcl_acap_apply( service = typed entity = entity access = NEW zcl_acap_access( ) )->run( VALUE #(
      apply = |{ call }NodeProperty='id',Levels=1,ExpandLevels=[\{"NodeID":"00010203-0405-0607-0809-0a0b0c0d0e01","Levels":1\}])|
      take = 10 count = abap_true ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = uuids-total ).
    " the same table as a tree of numbers
    entity-keys = VALUE #( ( `nodeno` ) ).
    entity-hierarchy = VALUE #( BASE entity-hierarchy node = `nodeno` parent = `Above` parent_field = `upno` ).
    DATA(numbers) = NEW zcl_acap_apply( service = typed entity = entity access = NEW zcl_acap_access( ) )->run( VALUE #(
      apply = |{ call }NodeProperty='{ entity-fields[ name = `nodeno` ]-prop }',Levels=1,ExpandLevels=[\{"NodeID":"101","Levels":1\}])| take = 10 count = abap_true ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = numbers-total ).
  ENDMETHOD.


  METHOD rings_and_orphans.
    " the parent of H is not there, I is its own parent, J and K are each other's
    DATA orders TYPE STANDARD TABLE OF zr_acaptestorder WITH EMPTY KEY.
    orders = VALUE #( createdAt = utclong_current( )
                      ( orderId = `UT_TH` customer = `UT_TX` ) ( orderId = `UT_TI` customer = `UT_TI` )
                      ( orderId = `UT_TJ` customer = `UT_TK` ) ( orderId = `UT_TK` customer = `UT_TJ` ) ).
    zcl_acap_mock=>insert( table = `zr_acaptestorder` data = orders ).
    cl_abap_unit_assert=>assert_equals( exp = `A000c F100c H200l` act = rows( |{ ut }/{ top( `,Levels=1` ) }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `` act = rows( |descendants{ nodes }filter(orderId eq 'UT_TJ'))| ) ).
  ENDMETHOD.


  METHOD put_draft.
    DATA(user) = cl_abap_context_info=>get_user_technical_name( ).
    TRY.
        DATA(uuid) = cl_system_uuid=>create_uuid_x16_static( ).
      CATCH cx_uuid_error.
        cl_abap_unit_assert=>fail( ).
    ENDTRY.
    INSERT zacap_draft_adm FROM @( VALUE #( draftuuid = uuid root_table = 'ZACAP_TST_ORD_D' created_at = utclong_current( ) created_by = user
                                            changed_at = utclong_current( ) changed_by = user in_process_by = user ) ).
    INSERT zacap_tst_ord_d FROM @( VALUE #( orderid = id customer = parent draftuuid = uuid hasactiveentity = active ) ).
    zcl_acap_source=>forget_drafts( ).
  ENDMETHOD.


  METHOD with_drafts.
    service = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `@hierarchy` ) ( `@odata.draft.enabled` ) ( `@odata.draft.table: zacap_tst_ord_d` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ( `createdAt` )
        ( `association Parent : Orders on customer = orderId` ) ) )
      reader      = NEW zcl_acap_meta_rtti( ) ).
    zcl_acap_source=>forget_drafts( ).
    DATA(all) = `A040e B121e D202l E302l C401l F510e G601l`.
    cl_abap_unit_assert=>assert_equals( exp = all act = rows( |{ ut }/{ top( ) }| ) ).
    " the same parent: the same tree, and every node once
    put_draft( id = `UT_TB` parent = `UT_TA` ).
    cl_abap_unit_assert=>assert_equals( exp = all act = rows( |{ ut }/{ top( ) }| ) ).
    " C moves below D, H is new below F
    put_draft( id = `UT_TC` parent = `UT_TD` ).
    put_draft( id = `UT_TH` parent = `UT_TF` active = abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = `A040e B131e D212e C303l E402l F520e G601l H701l` act = rows( |{ ut }/{ top( ) }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A030e B121e D202c E302l F420e G501l H601l`
      act = rows( |{ ut }/{ top( `,Levels=2,ExpandLevels=[{"NodeID":"UT_TB","Levels":1},{"NodeID":"UT_TD","Levels":0}]` ) }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A030e B121e D212e C303l`
      act = rows( |ancestors{ nodes }filter(orderId eq 'UT_TC'),keep start)/{ top( ) }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `D002c` act = rows( |ancestors{ nodes }filter(orderId eq 'UT_TC'),1)| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `D002c E102l` act = rows( |descendants{ nodes }filter(orderId eq 'UT_TB'),1)| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `F020e G101l H201l` act = rows( |descendants{ nodes }filter(orderId eq 'UT_TF'),keep start)| ) ).
    " who wants active entities only gets their tree
    cl_abap_unit_assert=>assert_equals( exp = all act = rows( |filter(IsActiveEntity eq true and startswith(orderId,'UT_T'))/{ top( ) }| ) ).
  ENDMETHOD.


  METHOD below_a_parent.
    " the nodes of UT_TB are the orders with its customer: B and C. Their parent A is not among them
    service = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Groups as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `composition Nodes : Nodes[] on customer = customer` )
        ( `@hierarchy` ) ( `entity Nodes as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `association Parent : Nodes on customer = orderId` ) ) )
      reader      = NEW zcl_acap_meta_rtti( ) ).
    DATA(apply) = NEW zcl_acap_apply( service = service entity = service-entities[ name = `Nodes` ] access = NEW zcl_acap_access( ) ).
    DATA(request) = VALUE zcl_acap_apply=>ty_request(
      apply   = `com.sap.vocabularies.Hierarchy.v1.TopLevels(HierarchyNodes=$root/Groups('UT_TB')/Nodes,HierarchyQualifier='NodesHierarchy',NodeProperty='orderId')`
      extra   = `p~customer = 'UT_TA'`
      context = `Groups(orderId='UT_TB')/Nodes`
      take    = 10 ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( apply->run( request )-rows ) ).
    " the nodes of another parent are not those of the path
    request-context = `Groups('UT_TF')/Nodes`.
    TRY.
        apply->run( request ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
    ENDTRY.
  ENDMETHOD.


  METHOD needs_association.
    TRY.
        zcl_acap_model=>build(
          declaration = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `@hierarchy` ) ( `entity Codes as projection on zr_acaptestcode` )
                                                         ( `key codeId` ) ( `association Up : Codes on text = codeId` ) ) )
          reader      = NEW zcl_acap_meta_rtti( ) ).
        cl_abap_unit_assert=>fail( `the table entity has no association _Up` ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( exp = `*_Up : association of many to one ZR_ACAPTESTCODE on _Up.*` act = error->message ).
    ENDTRY.
  ENDMETHOD.


  METHOD top_levels.
    cl_abap_unit_assert=>assert_equals( exp = `A000c F100c` act = rows( |{ ut }/{ top( `,Levels=1` ) }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A020e B101c C201l F310e G401l` act = rows( |{ ut }/{ top( `,Levels=2` ) }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A040e B121e D202l E302l C401l F510e G601l` act = rows( |{ ut }/{ top( ) }| ) ).
    " the order before it is that of the siblings
    cl_abap_unit_assert=>assert_equals( exp = `F010e G101l A220e C301l B401c`
                                        act = rows( |{ ut }/orderby(orderId desc)/{ top( `,Levels=2` ) }| ) ).
  ENDMETHOD.


  METHOD expand_levels.
    cl_abap_unit_assert=>assert_equals(
      exp = `A020e B101c C201l F300c`
      act = rows( |{ ut }/{ top( `,Levels=1,ExpandLevels=[{"NodeID":"UT_TA","Levels":1}]` ) }| ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `A040e B121e D202l E302l C401l F500c`
      act = rows( |{ ut }/{ top( `,Levels=2,ExpandLevels=[{"NodeID":"UT_TF","Levels":0},{"NodeID":"UT_TB","Levels":null}]` ) }| ) ).
    " all below A, but not below B
    cl_abap_unit_assert=>assert_equals(
      exp = `A020e B101c C201l F300c`
      act = rows( |{ ut }/{ top( `,Levels=1,ExpandLevels=[{"NodeID":"UT_TA"},{"NodeID":"UT_TB","Levels":0}]` ) }| ) ).
    " a node of Show comes with all above it
    cl_abap_unit_assert=>assert_equals( exp = `A020e B111e D202l F300c`
                                        act = rows( |{ ut }/{ top( `,Levels=1,Show=["UT_TD"]` ) }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A000c F110e G201l`
      act = rows( |{ ut }/{ top( `,Levels=1,Show=["UT_TG"],ExpandLevels=[{"NodeID":"UT_TB","Levels":1}]` ) }| ) ).
    " an expanded node in a collapsed one stays hidden, and so does all below it
    cl_abap_unit_assert=>assert_equals(
      exp = `A000c F110e G201l`
      act = rows( |{ ut }/{ top( `,Levels=2,ExpandLevels=[{"NodeID":"UT_TA","Levels":0},{"NodeID":"UT_TB","Levels":1},{"NodeID":"UT_TX","Levels":1}]` ) }| ) ).
  ENDMETHOD.


  METHOD ancestors.
    " what a tree table sends for a filter: the nodes found and all above them
    cl_abap_unit_assert=>assert_equals(
      exp = `A030e B121e D202l E302l`
      act = rows( |ancestors{ nodes }filter(orderId eq 'UT_TD' or orderId eq 'UT_TE'),keep start)/{ top( ) }| ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `A000c`
      act = rows( |ancestors{ nodes }search(UT_TD),keep start)/{ top( `,Levels=1` ) }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `B001c` act = rows( |ancestors{ nodes }filter(orderId eq 'UT_TD'),1)| ) ).
  ENDMETHOD.


  METHOD descendants.
    " what a tree table sends to expand a node
    cl_abap_unit_assert=>assert_equals( exp = `B001c C101l`
                                        act = rows( |descendants{ nodes }filter(orderId eq 'UT_TA'),1)| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `C301l B001e`
                                        act = replace( val  = rows( |descendants{ nodes }filter(orderId eq 'UT_TA'))/orderby(orderId desc)/filter(DistanceFromRoot eq 1)| )
                                                       sub  = `B021e` with = `B001e` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `F010e G101l`
                                        act = rows( |descendants{ nodes }filter(orderId eq 'UT_TF'),1,keep start)| ) ).
  ENDMETHOD.


  METHOD traverse.
    cl_abap_unit_assert=>assert_equals( exp = `A040e B121e D202l E302l C401l F510e G601l`
                                        act = rows( |{ ut }/traverse{ nodes }preorder)| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `G101l F010e C301l E502l D602l B421e A240e`
                                        act = rows( |{ ut }/traverse{ nodes }postorder,orderId desc)| ) ).
  ENDMETHOD.


  METHOD steps_together.
    " a node whose parent is filtered out: a root for TopLevels, but not for traverse, which knows the whole tree
    DATA(some) = `filter(orderId in ('UT_TB','UT_TD'))`.
    cl_abap_unit_assert=>assert_equals( exp = `B010e D101l` act = rows( |{ some }/{ top( ) }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `B011e D102l` act = rows( |{ some }/traverse{ nodes }preorder)| ) ).
    " two hierarchical steps, then an aggregation
    cl_abap_unit_assert=>assert_equals(
      exp = `D002l E102l`
      act = rows( |descendants{ nodes }filter(orderId eq 'UT_TA'))/descendants{ nodes }filter(orderId eq 'UT_TB'))| ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 1
      act = lines( NEW zcl_acap_apply( service = service entity = service-entities[ name = `Orders` ] access = NEW zcl_acap_access( )
                     )->run( VALUE #( apply = |{ ut }/{ top( ) }/filter(DrillState eq 'leaf')/aggregate($count as n)| take = 10 ) )-rows ) ).
  ENDMETHOD.


  METHOD errors.
    expect( apply = `ancestors($root/Orders,Other,orderId,filter(orderId eq 'A'))` status = 400 ).
    expect( apply = `ancestors($root/Plain,OrdersHierarchy,orderId,filter(orderId eq 'A'))` status = 400 ).
    expect( apply = `ancestors($root/Orders,OrdersHierarchy,customer,filter(orderId eq 'A'))` status = 400 ).
    expect( apply = `ancestors($root/Orders,OrdersHierarchy,orderId)` status = 400 ).
    expect( apply = |descendants{ nodes }filter(orderId eq 'A'),0)| status = 400 ).
    expect( apply = |traverse{ nodes }sideways)| status = 400 ).
    expect( apply = |aggregate($count as n)/{ top( ) }| status = 400 ).
    expect( apply = top( `,Levels=0` ) status = 400 ).
    expect( apply = top( `,ExpandLevels=[{"NodeID":"A","Levels":-1}]` ) status = 400 ).
    expect( apply = top( `,ExpandLevels=[{"NodeID"]` ) status = 400 ).
    expect( apply = top( `,Colour=1` ) status = 400 ).
    expect( apply = top( `,Show='A'` ) status = 400 ).
    expect( apply = |groupby((customer),{ top( ) })| status = 501 ).
  ENDMETHOD.

ENDCLASS.
