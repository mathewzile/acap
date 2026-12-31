CLASS ltc_model DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS written_names FOR TESTING RAISING cx_static_check.
    METHODS camel_names FOR TESTING.
    METHODS test_model FOR TESTING RAISING cx_static_check.
    METHODS types FOR TESTING RAISING cx_static_check.
    METHODS rename_and_flags FOR TESTING RAISING cx_static_check.
    METHODS errors FOR TESTING.
    METHODS managed_fields FOR TESTING RAISING cx_static_check.
    METHODS to_many FOR TESTING RAISING cx_static_check.
    METHODS wrong_annotations FOR TESTING.
    METHODS own_value_list_wins FOR TESTING RAISING cx_static_check.
    METHODS subset_of_fields FOR TESTING RAISING cx_static_check.
    METHODS subset_forms FOR TESTING RAISING cx_static_check.
    METHODS subset_errors FOR TESTING.
    METHODS hidden_link_fields FOR TESTING.
    METHODS path_errors FOR TESTING.
    METHODS localized_errors FOR TESTING.
    METHODS path_fields FOR TESTING RAISING cx_static_check.
    METHODS hierarchy FOR TESTING RAISING cx_static_check.
    METHODS hierarchy_errors FOR TESTING.
    METHODS aggregate_errors FOR TESTING.
    METHODS shown
      IMPORTING entity        TYPE string
                line          TYPE string DEFAULT ``
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.
    METHODS build
      IMPORTING lines         TYPE string_table
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    METHODS expect_error
      IMPORTING lines    TYPE string_table
                expected TYPE string.
ENDCLASS.


CLASS ltc_model IMPLEMENTATION.

  METHOD build.
    result = zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( lines ) reader = zcl_acap_meta_fake=>test_tables( ) ).
  ENDMETHOD.


  METHOD expect_error.
    TRY.
        build( lines ).
        cl_abap_unit_assert=>fail( `An error was expected` ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = expected act = error->get_text( ) ).
    ENDTRY.
  ENDMETHOD.


  METHOD hierarchy.
    LOOP AT VALUE string_table( ( `@hierarchy` ) ( `@hierarchy: Parent` ) ) INTO DATA(annotation).
      DATA(model) = build( VALUE #( ( `service S` ) ( annotation ) ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `association Parent : Orders on customer = orderId` ) ( `association Children : Orders[] on orderId = customer` ) ) ).
      DATA(entity) = model-entities[ 1 ].
      cl_abap_unit_assert=>assert_equals( act = entity-hierarchy
        exp = VALUE zif_acap_model=>ty_hierarchy( qualifier = `OrdersHierarchy` node = `orderid` parent = `Parent` parent_field = `customer` ) ).
      cl_abap_unit_assert=>assert_equals( exp = `LimitedDescendantCount DistanceFromRoot DrillState LimitedRank`
        act = concat_lines_of( table = VALUE string_table( FOR f IN entity-fields WHERE ( of_tree = abap_true ) ( f-prop ) ) sep = ` ` ) ).
      cl_abap_unit_assert=>assert_equals( exp = `Edm.String` act = entity-fields[ prop = `DrillState` ]-edm ).
    ENDLOOP.
    model = build( VALUE #( ( `service S` ) ( `@hierarchy: false` ) ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ) ).
    cl_abap_unit_assert=>assert_initial( model-entities[ 1 ]-hierarchy ).
  ENDMETHOD.


  METHOD aggregate_errors.
    TYPES: BEGIN OF ty_case,
             above TYPE string,
             field TYPE string,
             text  TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    DATA(on) = `@Aggregation.ApplySupported`.
    LOOP AT VALUE ty_cases(
      ( above = `` field = `price @Aggregation.default: #SUM` text = `*needs @Aggregation.ApplySupported above*` )
      ( above = on field = `price @Aggregation.default: SUM` text = `*Write once: @Aggregation.default*` )
      ( above = on field = `price @Aggregation.default: #MEDIAN` text = `*Write once: @Aggregation.default*` )
      ( above = on field = `product @Aggregation.default: #SUM` text = `*sum is not possible for product (Edm.String)*` )
      ( above = on field = `nothing @Aggregation.default: #SUM` text = `*nothing*` )
      ( above = on field = `price @Measures.Unit: nothing` text = `*nothing, the currency or unit of price, is not a field*` )
      ( above = on field = `price @Measures.Unit: quantity` text = `*quantity holds a currency or unit, so*` )
      ( above = on field = `product @Measures.Unit: product` text = `*product is no number*` )
      ( above = on field = `price @Measures.Unit: product @Measures.ISOCurrency: product` text = `*an amount has a currency or a unit*` )
      ( above = on field = `price @Aggregation.ApplySupported` text = `*is written above the entity line*` )
      ( above = `@Aggregation.ApplySupported: { Transformations: ['groupby'] }` field = `price` text = `*Write @Aggregation.ApplySupported alone*` )
      ( above = `@Aggregation.CustomAggregate #price: 'Edm.Decimal'` field = `price` text = `*Leave out @Aggregation.CustomAggregate*` )
      ( above = `@odata.singleton @Aggregation.ApplySupported` field = `price` text = `*not to a singleton*` )
      ) INTO DATA(case).
      TRY.
          build( VALUE #( ( `service S` ) ( case-above ) ( `entity I as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ( case-field ) ) ).
          cl_abap_unit_assert=>fail( |No error: { case-text }| ).
        CATCH zcx_acap_declaration INTO DATA(error).
          cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = case-text ).
      ENDTRY.
    ENDLOOP.
    " a unit that is not in the projection
    expect_error( lines = VALUE #( ( `service S` ) ( `entity I as projection on zr_acaptestitem excluding { product }` )
                                   ( `key orderId, itemNo` ) ( `price @Measures.Unit: product` ) )
                  expected = `line 2: entity I: product is not in the projection; a hidden field takes @cds.on.insert and @cds.on.update only` ).
  ENDMETHOD.


  METHOD hierarchy_errors.
    DATA(entity) = `entity O as projection on zr_acaptestorder`.
    DATA(key) = `key orderId`.
    DATA(up) = `association Up : O on customer = orderId`.
    TYPES: BEGIN OF ty_case,
             lines TYPE string_table,
             text  TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    LOOP AT VALUE ty_cases(
      ( lines = VALUE #( ( `@hierarchy` ) ( entity ) ( key ) ) text = `*needs a single key field and an association*` )
      ( lines = VALUE #( ( `@hierarchy` ) ( entity ) ( key ) ( `association Down : O[] on orderId = customer` ) )
        text = `*needs a single key field and an association*` )
      ( lines = VALUE #( ( `@hierarchy: Nope` ) ( entity ) ( key ) ( up ) ) text = `*Nope is not an association of O to one O*` )
      ( lines = VALUE #( ( `@hierarchy` ) ( entity ) ( key ) ( up ) ( `association Other : O on createdBy = orderId` ) )
        text = `*Up and Other can lead to the parent*` )
      ( lines = VALUE #( ( `@hierarchy: 'Up'` ) ( entity ) ( key ) ( up ) ) text = `*Write: @hierarchy*` )
      ( lines = VALUE #( ( entity ) ( key ) ( `customer @hierarchy` ) ( up ) ) text = `*is written above the entity line*` )
      ( lines = VALUE #( ( `@odata.singleton` ) ( `@hierarchy` ) ( entity ) ( key ) ( up ) ) text = `*not to a singleton*` )
      ( lines = VALUE #( ( `@hierarchy` ) ( entity ) ( key ) ( `total as DrillState` ) ( up ) ) text = `*adds DrillState, but O has something*` )
      ) INTO DATA(case).
      TRY.
          build( VALUE #( ( `service S` ) ( LINES OF case-lines ) ) ).
          cl_abap_unit_assert=>fail( |No error: { case-text }| ).
        CATCH zcx_acap_declaration INTO DATA(error).
          cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = case-text ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.


  METHOD subset_of_fields.
    DATA(model) = build( VALUE #(
      ( `service S` )
      ( `entity A as projection on zr_acaptestorder { // what is exposed` )
      ( `  key orderId,` )
      ( `  customer @title: 'Who, and why' @mandatory,` )
      ( `  total as amount @assert.range: [0, 9]` )
      ( `}` )
      ( `  createdBy @cds.on.insert: $user` )
      ( `  changedAt @cds.on.insert: $now @cds.on.update: $now` )
      ( `  customer @Core.Immutable` ) ) ).
    DATA(entity) = model-entities[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `orderId customer amount`
      act = concat_lines_of( table = VALUE string_table( FOR f IN entity-fields ( f-prop ) ) sep = ` ` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `createdat changedat createdby changedby`
      act = concat_lines_of( table = VALUE string_table( FOR h IN entity-hidden ( h-name ) ) sep = ` ` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ) act = entity-keys ).
    cl_abap_unit_assert=>assert_equals( exp = `Who, and why` act = entity-fields[ 2 ]-title ).
    cl_abap_unit_assert=>assert_equals( exp = `9` act = entity-fields[ 3 ]-range-high ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `customer` ) ) act = entity-required ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `customer` ) ) act = entity-immutable ).
    " filled, but no part of headers and preconditions
    cl_abap_unit_assert=>assert_equals( exp = `createdby` act = entity-created_by ).
    cl_abap_unit_assert=>assert_equals( exp = `changedat` act = entity-hidden_changed_at ).
    cl_abap_unit_assert=>assert_initial( entity-changed_at ).
  ENDMETHOD.


  METHOD shown.
    DATA(model) = build( VALUE #( ( `service S` ) ( |entity E as projection on zr_acaptestorder { entity }| ) ( line ) ) ).
    result = concat_lines_of( table = VALUE string_table( FOR f IN model-entities[ 1 ]-fields ( f-prop ) ) sep = ` ` ).
  ENDMETHOD.


  METHOD subset_forms.
    DATA(all) = `orderid customer total createdat changedat createdby changedby`.
    cl_abap_unit_assert=>assert_equals( exp = all act = shown( entity = `` line = `key orderid` ) ).
    cl_abap_unit_assert=>assert_equals( exp = all act = shown( entity = `{ * }` line = `key orderid` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `orderid customer total`
      act = shown( entity = `excluding { createdat, changedat, createdby, changedby }` line = `key orderid` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `orderid name createdat changedat createdby changedby`
      act = shown( entity = `{ *, customer as name } excluding { customer, total };` line = `key orderid` ) ).
    " the order is that of the table; a comma may stand behind the last item; key may be said twice
    cl_abap_unit_assert=>assert_equals( exp = `id total`
      act = shown( entity = `{ total, key orderid as id, }` line = `key orderid` ) ).
  ENDMETHOD.


  METHOD subset_errors.
    TYPES: BEGIN OF ty_case,
             list TYPE string,
             line TYPE string,
             text TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    DATA(cases) = VALUE ty_cases(
      ( list = `{ }` text = `*list is empty` )
      ( list = `{ key orderId, total, total }` text = `*total is in the field list twice` )
      ( list = `{ *, * }` text = `*takes one ***` )
      ( list = `{ *, total }` text = `*total is in #* already*` )
      ( list = `{ key orderId } excluding { total }` text = `*leaves fields out of*` )
      ( list = `{ * } excluding { }` text = `*excluded field list is empty*` )
      ( list = `{ * } excluding total` text = `*Write: excluding*` )
      ( list = `{ * } excluding { total as t }` text = `*has no alias` )
      ( list = `{ * } excluding { nope }` line = `key orderId` text = `*nope is not a field` )
      ( list = `{ key orderId, nope }` text = `*nope is not a field` )
      ( list = `{ key orderId, total * 2 }` text = `*Write each item as*` )
      ( list = `{ key orderId, key total * 2 as twice }` text = `*Unexpected 'total'*` )
      ( list = `{ key orderId, total * nope as twice }` text = `*nope*` )
      ( list = `{ key orderId, total * 2 as twice : Nonsense }` text = `*Nonsense*` )
      ( list = `{ key orderId, total * 2 as twice @mandatory }` text = `*twice*` )
      ( list = `{ key orderId, total * 2 as customer }` text = `*customer*` )
      ( list = `{ key orderId, total + customer as sum }` text = `*sum*` )
      ( list = `{ key orderId, sleep(total) as x }` text = `*sleep*` )
      ( list = `{ key orderId } where` text = `*where*` )
      ( list = `{ key orderId } where nope = 1` text = `*nope*` )
      ( list = `{ key orderId } where total` text = `*where: an operator was expected*` )
      ( list = `{ key orderId } where total = 1 or` text = `*` )
      ( list = `{ key orderId } where total = 1; drop` text = `*` )
      ( list = `{ key orderId, customer.name }` text = `*E has no association or composition customer` )
      ( list = `{ key orderId, virtual x : String }` text = `*Write each item as*` )
      ( list = `{ key orderId, customer enum { A } }` text = `*Write each item as*` )
      ( list = `{ key orderId, customer @mandatory total }` text = `*Expected a comma before 'total'*` )
      ( list = `{ key orderId @cds.search: { orderId } }` text = `*is written above the entity line` )
      ( list = `{ key orderId } { total }` text = `*Write: entity*` )
      ( list = `{ key orderId } @title: 'x'` text = `*Write @title above the entity line` )
      " what a hidden field cannot be
      ( list = `{ customer }` line = `key orderId` text = `*orderid is not in the projection*` )
      ( list = `{ customer }` text = `*declare the key*` )
      ( list = `excluding { total }` line = `key orderId, total` text = `*total is not in the projection*` )
      ( list = `{ key orderId }` line = `changedAt @cds.on.insert: $now @cds.on.update: $now @odata.etag`
        text = `*changedat is not in the projection*` )
      ( list = `{ key orderId }` line = `customer @mandatory` text = `*customer is not in the projection*` )
      ( list = `{ key orderId }` line = `customer @title: 'x'` text = `*customer is not in the projection*` )
      ( list = `{ key orderId }` line = `total @assert.range: [0, 9]` text = `*total is not in the projection*` )
      ( list = `{ key orderId }` line = `customer @cds.on.insert: $now` text = `*customer holds a time stamp*` )
      " the hidden value would be shown under that name
      ( list = `{ key orderId }` line = `virtual customer : String` text = `*virtual customer has the name of a column that is not*` )
      ( list = `{ key orderId }` line = `association A : E on customer = orderId` text = `*customer is not in the projection*` ) ).
    LOOP AT cases INTO DATA(case).
      TRY.
          shown( entity = case-list line = case-line ).
          cl_abap_unit_assert=>fail( |{ case-list } { case-line }: an error was expected| ).
        CATCH zcx_acap_declaration INTO DATA(error).
          cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = case-text ).
      ENDTRY.
    ENDLOOP.
    " a condition and a search name what is exposed
    LOOP AT VALUE string_table( ( `@cds.search: { customer }` ) ( `@assert.unique.a: [ customer ]` ) ( `@restrict: [{ grant: '*', where: (customer = $user) }]` ) ) INTO DATA(above).
      TRY.
          build( VALUE #( ( `service S` ) ( above ) ( `entity E as projection on zr_acaptestorder { key orderId }` ) ) ).
          cl_abap_unit_assert=>fail( |{ above }: an error was expected| ).
        CATCH zcx_acap_declaration INTO error.
          cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `*customer*` ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.


  METHOD path_errors.
    TYPES: BEGIN OF ty_case,
             above TYPE string,
             list  TYPE string,
             line  TYPE string,
             text  TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    LOOP AT VALUE ty_cases(
        ( list = `*, One.nope` text = `*nope is not a field of D*` )
        ( list = `*, Nope.weight` text = `*E has no association or composition Nope` )
        ( list = `*, one.weight` text = `*E has no association or composition one` )
        ( list = `*, One.weight, One.weight` text = `*weight is in the field list twice` )
        ( list = `*, One.weight as total` text = `*has the name of a column of the table*` )
        ( list = `*, One.weight as Many` text = `*has the name of another property, composition or association` )
        ( list = `*, One.carrier @mandatory` text = `*is a field of another entity*` )
        ( list = `*, One.carrier @Core.Immutable` text = `*is a field of another entity*` )
        ( list = `*, One.carrier` line = `carrier @assert.format: 'a'` text = `*is a field of another entity*` )
        ( list = `*, key One.carrier` text = `*cannot be a key*` )
        ( list = `*, Loose.product` text = `*do not name the whole key of I*` )
        ( list = `*, One.weight as zn_a` text = `*not begin with zn_*` )
        " a row for each child
        ( list = `*, Many.product` text = `*its key needs Many.itemNo` )
        ( list = `*, key Many.itemNo, Many.product, Others.weight` text = `*one to-many association or composition only` )
        ( above = `@Capabilities.UpdateRestrictions.Updatable: true` list = `*, key Many.itemNo` text = `*it is read only` )
        ( above = `@odata.singleton` list = `*, key Many.itemNo` text = `*` )
        " a composition of one
        ( list = `*` line = `composition C : I on orderId = orderId` text = `*leave itemNo of the key open; write I[*` )
        ( list = `*, One.weight` line = `association A : D on weight = weight` text = `*can only link fields of the tables*` )
        ) INTO DATA(case).
      TRY.
          build( VALUE #( ( `service S` ) ( case-above ) ( |entity E as projection on zr_acaptestorder \{ { case-list } \}| )
                          ( `key orderId` ) ( case-line )
                          ( `association One : D on orderId = orderId` ) ( `association Many : I[] on orderId = orderId` )
                          ( `association Others : D[] on orderId = orderId` ) ( `association Loose : I on orderId = orderId` )
                          ( `entity D as projection on zr_acaptestdetail` ) ( `key orderId` )
                          ( `entity I as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ) ).
          cl_abap_unit_assert=>fail( |{ case-above } { case-list } { case-line }: an error was expected| ).
        CATCH zcx_acap_declaration INTO DATA(error).
          cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = case-text ).
      ENDTRY.
    ENDLOOP.
    " two fields that lead to each other
    TRY.
        build( VALUE #( ( `service S` ) ( `entity A as projection on zr_acaptestorder { *, B.x }` ) ( `key orderId` )
                        ( `association B : B on orderId = orderId` )
                        ( `entity B as projection on zr_acaptestdetail { *, A.x }` ) ( `key orderId` )
                        ( `association A : A on orderId = orderId` ) ) ).
        cl_abap_unit_assert=>fail( `a circle` ).
      CATCH zcx_acap_declaration INTO error.
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `*leads back to itself` ).
    ENDTRY.
  ENDMETHOD.


  METHOD localized_errors.
    TYPES: BEGIN OF ty_case,
             line TYPE string,
             link TYPE string,
             text TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    DATA(texts) = `composition texts : T[] on codeId = codeId`.
    LOOP AT VALUE ty_cases(
        ( line = `localized nope` link = texts text = `*localized nope is not a field` )
        ( line = `localized codeId` link = texts text = `*must be a character field, and no key*` )
        ( line = `localized text` text = `*needs composition texts*` )
        ( line = `localized text` link = `composition texts : T[] on text = codeId` text = `*` )
        ( line = `localized text as name` link = texts text = `*needs a field name of the same type*` )
        ) INTO DATA(case).
      TRY.
          DATA(model) = build( VALUE #( ( `service S` ) ( `entity C as projection on zr_acaptestcode` ) ( `key codeId` ) ( case-line ) ( case-link )
                                        ( `entity T as projection on zr_acaptestcodetext` ) ( `key codeId, locale` ) ) ).
          " the texts may hang on another field than the key
          cl_abap_unit_assert=>assert_equals( exp = `*` act = case-text msg = |{ case-line } { case-link }: an error was expected| ).
          cl_abap_unit_assert=>assert_true( model-entities[ 1 ]-fields[ name = `text` ]-localized ).
        CATCH zcx_acap_declaration INTO DATA(error).
          cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = case-text ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.


  METHOD path_fields.
    DATA(model) = build( VALUE #(
      ( `service S` )
      ( `entity E as projection on zr_acaptestorder { *, Own.carrier, Own.weight @readonly, Seen.shipOn as shipped }` )
      ( `key orderId` )
      ( `composition Own : D on orderId = orderId` ) ( `association Seen : D on orderId = orderId` )
      ( `entity D as projection on zr_acaptestdetail` ) ( `key orderId` ) ( `carrier @title: 'Carrier'` ) ( `weight, shipOn` ) ) ).
    DATA(entity) = model-entities[ name = `E` ].
    " a composition of one is written with its parent, an association is not
    cl_abap_unit_assert=>assert_false( entity-fields[ name = `carrier` ]-read_only ).
    cl_abap_unit_assert=>assert_equals( exp = `Own` act = entity-fields[ name = `carrier` ]-via ).
    cl_abap_unit_assert=>assert_equals( exp = `Carrier` act = entity-fields[ name = `carrier` ]-title ).
    cl_abap_unit_assert=>assert_true( entity-fields[ name = `weight` ]-read_only ).
    cl_abap_unit_assert=>assert_true( entity-fields[ name = `shipped` ]-read_only ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.Date` act = entity-fields[ name = `shipped` ]-edm ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( entity-view-joins ) ).
    cl_abap_unit_assert=>assert_true( entity-updatable ).
    " an entity without such fields is read from its table
    cl_abap_unit_assert=>assert_equals( exp = `ZR_ACAPTESTDETAIL` act = zcl_acap_source=>from( model-entities[ name = `D` ] ) ).
  ENDMETHOD.


  METHOD hidden_link_fields.
    expect_error( lines = VALUE #( ( `service S` ) ( `entity O as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( `composition Items : I[] on customer = product` )
                                   ( `entity I as projection on zr_acaptestitem { key orderId, key itemNo }` ) )
                  expected = `line 4: entity O: composition Items: product is not in the projection of I` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity O as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( `association Item : I[] on customer = product` )
                                   ( `entity I as projection on zr_acaptestitem { key orderId, key itemNo }` ) )
                  expected = `line 4: entity O: association Item: product is not in the projection of I` ).
  ENDMETHOD.


  METHOD managed_fields.
    DATA(model) = build( VALUE #(
      ( `service S` ) ( `entity A as projection on zr_acaptestorder` ) ( `  key orderId` )
      ( `  createdAt @cds.on.insert: $now` ) ( `  createdBy @cds.on.insert: $user` )
      ( `  changedAt @cds.on: { insert: $now, update: $now }` ) ( `  changedBy @cds.on.insert: $user @cds.on.update: $user` )
      ( `  customer @mandatory @Core.Immutable` ) ) ).
    DATA(fields) = model-entities[ 1 ]-fields.
    " what ACAP fills the client cannot send
    cl_abap_unit_assert=>assert_true( fields[ name = `createdat` ]-read_only ).
    cl_abap_unit_assert=>assert_true( fields[ name = `changedby` ]-read_only ).
    cl_abap_unit_assert=>assert_false( fields[ name = `customer` ]-read_only ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity A as projection on zr_acaptestorder` ) ( `  key orderId` ) ( `  customer @cds.on.insert: $now` ) )
                  expected = `line 2: entity A: customer holds a time stamp, so it must be a utclong` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity A as projection on zr_acaptestorder` ) ( `  key orderId` ) ( `  total @cds.on.insert: $user @cds.on.update: $user` ) )
                  expected = `line 2: entity A: total holds a user name, so it must be a character field of 12 or more` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity A as projection on zr_acaptestorder` ) ( `  key orderId` ) ( `  nope @mandatory` ) )
                  expected = `line 2: entity A: @mandatory nope is not a field` ).
  ENDMETHOD.


  METHOD to_many.
    DATA(model) = build( VALUE #(
      ( `service S` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `  association Same : Orders[] on customer = customer` )
      ( `  association First : Orders on customer = customer` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` ) ) ).
    DATA(orders) = model-entities[ name = `Orders` ].
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( orders-compositions ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Same` act = orders-to_many[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `First` act = orders-associations[ 1 ]-name ).
    " reads take compositions and to-many associations alike
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( orders-collections ) ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( `association A : E[] on customer = customer` )
                                   ( `association A : E on customer = customer` ) )
                  expected = `line 5: entity E: association A is declared twice` ).
  ENDMETHOD.


  METHOD own_value_list_wins.
    DATA(model) = build( VALUE #(
      ( `service S` ) ( `@cds.odata.valuelist` )
      ( `entity Orders as projection on zr_acaptestorder` ) ( `  key orderId as id` )
      ( `entity Items as projection on zr_acaptestitem` ) ( `  key orderId, itemNo` )
      ( `  association Order : Orders on orderId = orderId` )
      ( `entity Notes as projection on zr_acaptestnote` )
      ( `  key orderId @Common.ValueList: { CollectionPath: 'Items', Label: 'Mine', Parameters: [{` )
      ( `        $Type: 'Common.ValueListParameterIn', LocalDataProperty: orderId, ValueListProperty: 'orderId' }] }` )
      ( `  key itemNo, noteNo` )
      ( `  association Order : Orders on orderId = orderId` ) ) ).
    DATA(offered) = model-entities[ name = `Items` ]-fields[ name = `orderid` ]-value_list.
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = offered-label ).
    cl_abap_unit_assert=>assert_equals( exp = `id` act = offered-parameters[ 1 ]-value ).
    DATA(own) = model-entities[ name = `Notes` ]-fields[ name = `orderid` ]-value_list.
    cl_abap_unit_assert=>assert_equals( exp = `Mine` act = own-label ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = own-entity ).
  ENDMETHOD.


  METHOD wrong_annotations.
    " each line stands right of the field customer, total or orderId, or above the entity
    TYPES: BEGIN OF ty_case,
             above TYPE string,
             field TYPE string,
             text  TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    DATA(cases) = VALUE ty_cases(
      ( field = `customer @assert.range: [1, 2]` text = `*is for numbers, dates and time stamps` )
      ( field = `total @assert.range: [5, 2]` text = `*smallest value 5 is larger than 2` )
      ( field = `total @assert.range: ['a', _]` text = `*'a' is no limit for Edm.Decimal*` )
      ( field = `createdAt @assert.range: ['2026-01-01', _]` text = `*'2026-01-01' is no limit for Edm.DateTimeOffset*` )
      ( field = `total @assert.format: 'a'` text = `*is for a character field*` )
      ( field = `customer @assert.format: '[a-'` text = `*is no regular expression*` )
      ( field = `customer @Common.ValueListWithFixedValues` text = `*no value list` )
      ( field = `customer @Common.ValueList: { CollectionPath: 'Nope', Parameters: [{ $Type: 'Common.ValueListParameterOut' }] }`
        text  = `*'Nope' is not an entity set*` )
      ( field = `customer @Common.ValueList: { CollectionPath: 'E' }` text = `*has no Parameters` )
      ( field = `customer @Common.ValueList: { CollectionPath: 'E', Parameters: [{ $Type: 'Common.ValueListParameterOut', ` &&
                `LocalDataProperty: customer, ValueListProperty: 'nope' }] }` text = `*'nope' is not a property of E` )
      ( field = `customer @Common.ValueList: { CollectionPath: 'E', Parameters: [{ $Type: 'Common.ValueListParameterOut', ` &&
                `ValueListProperty: 'customer' }] }` text = `*does not fit Out` )
      ( above = `@Common.SideEffects: { SourceProperties: [customer] }` text = `*needs TargetProperties or TargetEntities` )
      ( above = `@Common.SideEffects: { TargetProperties: [nope] }` text = `*'nope', which is no property` )
      ( above = `@Common.SideEffects: { TargetEntities: [Items] }` text = `*'Items', which is no navigation property` )
      ( above = `@cds.search: { nope }` text = `*@cds.search nope is not a field` )
      ( above = `@odata.singleton @upsert` text = `*is one row that exists*` ) ).
    LOOP AT cases INTO DATA(case).
      TRY.
          build( VALUE #( ( `service S` ) ( case-above ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` )
                          ( case-field ) ) ).
          cl_abap_unit_assert=>fail( |{ case-above }{ case-field }: an error was expected| ).
        CATCH zcx_acap_declaration INTO DATA(error).
          cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = case-text ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.


  METHOD written_names.
    " capitals come from any entity on the same table; an alias belongs to its own entity
    DATA(model) = build( VALUE #(
      ( `service S` )
      ( `entity A as projection on zr_acaptestorder` ) ( `  key orderId as id` ) ( `  createdAt, total as grandTotal` )
      ( `entity B as projection on zr_acaptestorder` ) ( `  key orderid` ) ) ).
    DATA(first) = model-entities[ 1 ]-fields.
    DATA(second) = model-entities[ 2 ]-fields.
    cl_abap_unit_assert=>assert_equals( exp = `id` act = first[ name = `orderid` ]-prop ).
    cl_abap_unit_assert=>assert_equals( exp = `grandTotal` act = first[ name = `total` ]-prop ).
    cl_abap_unit_assert=>assert_equals( exp = `createdAt` act = first[ name = `createdat` ]-prop ).
    cl_abap_unit_assert=>assert_equals( exp = `orderId` act = second[ name = `orderid` ]-prop ).
    cl_abap_unit_assert=>assert_equals( exp = `createdAt` act = second[ name = `createdat` ]-prop ).
    cl_abap_unit_assert=>assert_equals( exp = `total` act = second[ name = `total` ]-prop ).
    " a field nobody writes with capitals stays in lower case
    cl_abap_unit_assert=>assert_equals( exp = `changedby` act = first[ name = `changedby` ]-prop ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity A as projection on zr_acaptestorder` ) ( `key orderId` ) ( `createdAt, CreatedAt` ) )
                  expected = `line 2: entity A: createdAt and CreatedAt write one field with different capitals` ).
  ENDMETHOD.


  METHOD camel_names.
    cl_abap_unit_assert=>assert_equals( exp = `orderId` act = zcl_acap_model=>camel( `ORDER_ID` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `itemNo` act = zcl_acap_model=>camel( `ITEM_NO` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `customer` act = zcl_acap_model=>camel( `customer` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `aBC` act = zcl_acap_model=>camel( `a_b_c` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `a` act = zcl_acap_model=>camel( `_a_` ) ).
  ENDMETHOD.


  METHOD test_model.
    DATA(model) = build( VALUE #(
      ( `service Orders` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( model-entities ) ).
    DATA(orders) = model-entities[ name = `Orders` ].
    cl_abap_unit_assert=>assert_equals( exp = 7 act = lines( orders-fields ) ).
    cl_abap_unit_assert=>assert_equals( exp = `orderId` act = orders-fields[ 1 ]-prop ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = orders-fields[ 1 ]-is_key ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = orders-fields[ 2 ]-is_key ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ) act = orders-keys ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = orders-compositions[ 1 ]-target ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ( `itemno` ) )
                                        act = model-entities[ name = `Items` ]-keys ).
  ENDMETHOD.


  METHOD types.
    DATA(model) = build( VALUE #(
      ( `service Orders` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` ) ) ).
    DATA(orders) = model-entities[ name = `Orders` ]-fields.
    cl_abap_unit_assert=>assert_equals( exp = `Edm.String` act = orders[ name = `orderid` ]-edm ).
    cl_abap_unit_assert=>assert_equals( exp = 10 act = orders[ name = `orderid` ]-length ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.Decimal` act = orders[ name = `total` ]-edm ).
    " 8 bytes of packed number hold 15 digits
    cl_abap_unit_assert=>assert_equals( exp = 15 act = orders[ name = `total` ]-length ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = orders[ name = `total` ]-decimals ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.DateTimeOffset` act = orders[ name = `createdat` ]-edm ).
    DATA(items) = model-entities[ name = `Items` ]-fields.
    cl_abap_unit_assert=>assert_equals( exp = `Edm.String` act = items[ name = `itemno` ]-edm ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.Int32` act = items[ name = `quantity` ]-edm ).
    cl_abap_unit_assert=>assert_equals( exp = 11 act = items[ name = `price` ]-length ).
  ENDMETHOD.


  METHOD rename_and_flags.
    DATA(model) = build( VALUE #(
      ( `service Orders` )
      ( `@Capabilities.InsertRestrictions.Insertable: false` )
      ( `@auth: { object: 'zacap_orders' }` )
      ( `@cds.search: { customer }` )
      ( `entity Orders as projection on zr_acaptestorder` )
      ( `  key orderId` )
      ( `  customer as buyer @title: 'Buyer'` )
      ( `  total @readonly` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Buyer` act = model-entities[ 1 ]-fields[ name = `customer` ]-title ).
    DATA(orders) = model-entities[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `buyer` act = orders-fields[ name = `customer` ]-prop ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = orders-fields[ name = `customer` ]-searchable ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = orders-fields[ name = `total` ]-read_only ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = orders-fields[ name = `customer` ]-read_only ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = orders-updatable ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = orders-insertable ).
    cl_abap_unit_assert=>assert_equals( exp = `zacap_orders` act = orders-auth ).
  ENDMETHOD.


  METHOD errors.
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on nothing_like_this` ) ( `key a` ) )
                  expected = `line 2: entity E: nothing_like_this does not exist` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) )
                  expected = |line 2: entity E: declare the key with 'key <field>'; the fields of a table entity do not say which are keys| ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key nope` ) )
                  expected = `line 2: entity E: key nope is not a field` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` ) ( `nope @readonly` ) )
                  expected = `line 2: entity E: @readonly nope is not a field` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` ) ( `nope as x` ) )
                  expected = `line 2: entity E: nope is not a field` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( `customer as total` ) )
                  expected = `line 2: entity E: two fields are called total` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( `composition C : Missing on orderId = orderId` ) )
                  expected = `line 4: entity E: composition C points to Missing, which is not declared` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( `composition C : E on orderId = orderId` ) )
                  expected = `line 4: entity E: composition C points to its own entity; use an association with [] for a tree` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( `composition customer : I[] on orderId = orderId` )
                                   ( `entity I as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) )
                  expected = `line 4: entity E: composition customer has the name of a field` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( `composition C : I[] on nope = orderId` )
                                   ( `entity I as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) )
                  expected = `line 4: entity E: nope is not a field` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on zr_acaptestorder` ) ( `key orderId` )
                                   ( `composition C : I[] on orderId = nope` )
                                   ( `entity I as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) )
                  expected = `line 4: entity E: composition C: nope is not a field of I` ).
    expect_error( lines = VALUE #( ( `service S` )
                                   ( `entity A as projection on zr_acaptestorder` ) ( `key orderId` ) ( `composition C : I[] on orderId = orderId` )
                                   ( `entity B as projection on zr_acaptestorder` ) ( `key orderId` ) ( `composition D : I[] on orderId = orderId` )
                                   ( `entity I as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) )
                  expected = `line 4: entity I has two parents: A and B` ).
  ENDMETHOD.

ENDCLASS.
