CLASS ltc_virtuals DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS declared_and_modelled FOR TESTING RAISING cx_static_check.
    METHODS errors FOR TESTING.
    METHODS texts_errors FOR TESTING.
    METHODS languages FOR TESTING.
    METHODS model_error
      IMPORTING line          TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.


CLASS ltc_virtuals IMPLEMENTATION.

  METHOD declared_and_modelled.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `service S` ) ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
      ( `virtual open_items : Integer` ) ( `virtual Label : String @title: 'A label';` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( declaration-entities[ 1 ]-virtuals ) ).
    cl_abap_unit_assert=>assert_equals( exp = `label` act = declaration-entities[ 1 ]-virtuals[ 2 ]-name ).
    DATA(service) = zcl_acap_model=>build( declaration = declaration reader = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(field) = service-entities[ 1 ]-fields[ name = `open_items` ].
    cl_abap_unit_assert=>assert_equals( exp = `openItems` act = field-prop ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.Int32` act = field-edm ).
    cl_abap_unit_assert=>assert_true( field-virtual ).
    cl_abap_unit_assert=>assert_true( field-read_only ).
    cl_abap_unit_assert=>assert_false( service-entities[ 1 ]-fields[ name = `orderid` ]-virtual ).
  ENDMETHOD.


  METHOD texts_errors.
    cl_abap_unit_assert=>assert_char_cp( act = model_error( `customer @Common.Text: nope` ) exp = `*nope is not a field*` ).
    cl_abap_unit_assert=>assert_char_cp( act = model_error( `nothing @Common.Text: customer` ) exp = `*nothing is not a field*` ).
    TRY.
        zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `entity E as projection on t` ) ( `a @Common.Text: 'b'` ) ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `*Write once: @Common.Text: <field>*` ).
    ENDTRY.
  ENDMETHOD.


  METHOD languages.
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `de-ch` ) ( `de` ) ( `en` ) )
                                        act = zcl_acap_source=>languages( `de-CH, de;q=0.9, en;q=0.5` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `fr` ) )
                                        act = zcl_acap_source=>languages( `*;q=0.1, fr, de;q=0` ) ).
    cl_abap_unit_assert=>assert_initial( zcl_acap_source=>languages( `` ) ).
    cl_abap_unit_assert=>assert_initial( zcl_acap_source=>languages( `!!!;q=x` ) ).
    " the order of q decides, then the order written
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `es` ) ( `it` ) ( `de` ) )
                                        act = zcl_acap_source=>languages( `de;q=0.5, es, it` ) ).
  ENDMETHOD.


  METHOD model_error.
    TRY.
        zcl_acap_model=>build(
          declaration = zcl_acap_parser=>parse( VALUE #(
            ( `service S` ) ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ( line ) ) )
          reader      = zcl_acap_meta_fake=>test_tables( ) ).
        cl_abap_unit_assert=>fail( |{ line }: an error was expected| ).
      CATCH zcx_acap_declaration INTO DATA(error).
        result = error->get_text( ).
    ENDTRY.
  ENDMETHOD.


  METHOD errors.
    cl_abap_unit_assert=>assert_char_cp( act = model_error( `virtual x : Banana` ) exp = `*has the type Banana*` ).
    cl_abap_unit_assert=>assert_char_cp( act = model_error( `virtual customer : String` ) exp = `*has the name of a field*` ).
    cl_abap_unit_assert=>assert_char_cp( act = model_error( `virtual orderId : String` ) exp = `*has the name of a field*` ).
    cl_abap_unit_assert=>assert_char_cp( act = model_error( `virtual x : String @mandatory` )
                                         exp = `*a virtual property takes a title and a description only` ).
    TRY.
        zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `entity E as projection on t` ) ( `virtual a` ) ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `*Write: virtual <name> : <Type>*` ).
    ENDTRY.
    TRY.
        zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `entity E as projection on t` ) ( `virtual a : String` ) ( `virtual a : String` ) ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_acap_declaration INTO error.
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `*declared twice*` ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.


CLASS ltc_operations DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS declared FOR TESTING RAISING cx_static_check.
    METHODS model_resolves FOR TESTING RAISING cx_static_check.
    METHODS associations FOR TESTING RAISING cx_static_check.
    METHODS declaration_errors FOR TESTING.
    METHODS model_errors FOR TESTING.
    METHODS expect_parse_error
      IMPORTING line     TYPE string
                expected TYPE string.
    METHODS expect_model_error
      IMPORTING line     TYPE string
                expected TYPE string.
    METHODS lines_with
      IMPORTING line          TYPE string
      RETURNING VALUE(result) TYPE string_table.
ENDCLASS.


CLASS ltc_operations IMPLEMENTATION.

  METHOD lines_with.
    result = VALUE #( ( `service S` ) ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ( line ) ).
  ENDMETHOD.


  METHOD declared.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `service S` ) ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
      ( `action Approve on Orders (reason : String, level : Integer) returns Orders` )
      ( `ACTION Reset on Orders[] ()` )
      ( `function Total() returns Decimal` )
      ( `function Ids on Orders [] ( ) returns String[]` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 4 act = lines( declaration-operations ) ).
    DATA(approve) = declaration-operations[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `Approve` act = approve-name ).
    cl_abap_unit_assert=>assert_false( approve-is_function ).
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = approve-entity ).
    cl_abap_unit_assert=>assert_false( approve-collection ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( approve-params ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Integer` act = approve-params[ 2 ]-type ).
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = approve-returns ).
    cl_abap_unit_assert=>assert_true( declaration-operations[ 2 ]-collection ).
    cl_abap_unit_assert=>assert_initial( declaration-operations[ 2 ]-returns ).
    cl_abap_unit_assert=>assert_true( declaration-operations[ 3 ]-is_function ).
    cl_abap_unit_assert=>assert_initial( declaration-operations[ 3 ]-entity ).
    cl_abap_unit_assert=>assert_true( declaration-operations[ 4 ]-returns_many ).
  ENDMETHOD.


  METHOD model_resolves.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` ) ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `action Approve on Orders (reason : String, at : DateTime) returns Orders` )
        ( `function Total() returns Decimal` ) ( `function Ids on Orders[] () returns UUID[]` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( service-operations ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.DateTimeOffset` act = service-operations[ 1 ]-params[ 2 ]-edm ).
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = service-operations[ 1 ]-returns_entity ).
    cl_abap_unit_assert=>assert_initial( service-operations[ 1 ]-returns_edm ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.Decimal` act = service-operations[ 2 ]-returns_edm ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.Guid` act = service-operations[ 3 ]-returns_edm ).
  ENDMETHOD.


  METHOD expect_parse_error.
    TRY.
        zcl_acap_parser=>parse( lines_with( line ) ).
        cl_abap_unit_assert=>fail( |no error for { line }| ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = expected ).
    ENDTRY.
  ENDMETHOD.


  METHOD expect_model_error.
    TRY.
        zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( lines_with( line ) ) reader = zcl_acap_meta_fake=>test_tables( ) ).
        cl_abap_unit_assert=>fail( |no error for { line }| ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = expected ).
    ENDTRY.
  ENDMETHOD.


  METHOD declaration_errors.
    expect_parse_error( line = `action Approve` expected = `*Write: action*` ).
    expect_parse_error( line = `action Approve on Orders returns Orders` expected = `*parameter list in parentheses*` ).
    expect_parse_error( line = `action Approve (reason String)` expected = `*<name> : <Type>*` ).
    expect_parse_error( line = `action Approve (reason : String` expected = `*not closed*` ).
    expect_parse_error( line = `action Approve (a : String, a : String)` expected = `*declared twice*` ).
    expect_parse_error( line = `action Approve () gives Orders` expected = `*Write: action*` ).
    expect_parse_error( line = `action Approve () returns Orders extra` expected = `*Unexpected 'extra'*` ).
  ENDMETHOD.


  METHOD associations.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `association Order : Orders on orderId = orderId` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(items) = service-entities[ name = `Items` ].
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( items-associations ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = items-associations[ 1 ]-target ).
    cl_abap_unit_assert=>assert_equals( exp = `orderid` act = items-associations[ 1 ]-links[ 1 ]-child_field ).
    cl_abap_unit_assert=>assert_initial( items-compositions ).
    " the metadata carries the navigation property and the referential constraint
    DATA(metadata) = zcl_acap_csdl=>metadata( service ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = metadata sub = `<NavigationProperty Name="Order" Type="S.Orders"><ReferentialConstraint Property="orderId" ReferencedProperty="orderId"/>` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = metadata sub = `<NavigationPropertyBinding Path="Order" Target="Orders"/>` ) >= 0 ) ).
    " the line is checked as a composition is
    expect_parse_error( line = `association Order : Orders` expected = `*Write: association*` ).
    expect_model_error( line = `association Order : Nobody on orderId = orderId` expected = `*Nobody, which is not declared*` ).
    expect_model_error( line = `association Order : Orders on nope = orderId` expected = `*nope is not a field*` ).
    expect_model_error( line = `association Order : Orders on orderId = nope` expected = `*nope is not a field*` ).
    expect_model_error( line = `association total : Orders on orderId = orderId` expected = `*name of a property*` ).
  ENDMETHOD.


  METHOD model_errors.
    expect_model_error( line = `action Approve on Nobody () ` expected = `*Nobody, which is not declared*` ).
    expect_model_error( line = `action Orders ()` expected = `*name of an entity*` ).
    expect_model_error( line = `action Approve (a : Text)` expected = `*parameter a has the type Text*` ).
    expect_model_error( line = `action Approve () returns Nothing` expected = `*neither a type nor a declared entity*` ).
    expect_model_error( line = `function Total ()` expected = `*needs returns*` ).
    expect_model_error( line = `action Approve on Orders[]` expected = `*Write: action*` ).
    expect_model_error( line = `action Approve [] ()` expected = `*Write: action*` ).
  ENDMETHOD.

ENDCLASS.


CLASS ltc_parser DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS full_declaration FOR TESTING RAISING cx_static_check.
    METHODS comments_and_blanks FOR TESTING RAISING cx_static_check.
    METHODS keywords_ignore_case FOR TESTING RAISING cx_static_check.
    METHODS spacing_is_free FOR TESTING RAISING cx_static_check.
    METHODS several_links FOR TESTING RAISING cx_static_check.
    METHODS etag_and_upsert FOR TESTING RAISING cx_static_check.
    METHODS auth_and_managed FOR TESTING RAISING cx_static_check.
    METHODS streams FOR TESTING RAISING cx_static_check.
    METHODS errors FOR TESTING.
    METHODS old_names FOR TESTING.
    METHODS who_may_write FOR TESTING RAISING cx_static_check.
    METHODS filter_text FOR TESTING RAISING cx_static_check.
    METHODS restrictions FOR TESTING RAISING cx_static_check.
    METHODS user_interface FOR TESTING RAISING cx_static_check.
    METHODS one_entity
      IMPORTING above         TYPE string OPTIONAL
                field         TYPE string DEFAULT `a`
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_decl_entity
      RAISING   zcx_acap_declaration.
    METHODS error_text
      IMPORTING lines         TYPE string_table
      RETURNING VALUE(result) TYPE string.
    METHODS expect_error
      IMPORTING lines    TYPE string_table
                expected TYPE string.
ENDCLASS.


CLASS ltc_parser IMPLEMENTATION.

  METHOD one_entity.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( above ) ( `entity E as projection on t` )
                                                         ( `key id` ) ( field ) ) ).
    result = declaration-entities[ 1 ].
  ENDMETHOD.


  METHOD old_names.
    " each says what to write now
    TYPES: BEGIN OF ty_case,
             old TYPE string,
             new TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    LOOP AT VALUE ty_cases( ( old = `@insertable` new = `nothing` ) ( old = `@updatable` new = `nothing` )
                            ( old = `@deletable` new = `nothing` ) ( old = `@required` new = `@mandatory` )
                            ( old = `@immutable` new = `@Core.Immutable` ) ( old = `@createdat` new = `@cds.on.insert: $now` )
                            ( old = `@createdby` new = `@cds.on.insert: $user` ) ( old = `@changedat` new = `@cds.on.update: $now` )
                            ( old = `@changedby` new = `@cds.on.update: $user` ) ( old = `@etag` new = `@odata.etag` )
                            ( old = `@singleton` new = `@odata.singleton` ) ( old = `@maxpagesize: 5` new = `@cds.query.limit` )
                            ( old = `@searchable` new = `@cds.search` ) ( old = `@mediatype: m` new = `@Core.MediaType` )
                            ( old = `@filename: f` new = `@Core.ContentDisposition.Filename` )
                            ( old = `@accept: 'a/b'` new = `@Core.AcceptableMediaTypes` )
                            ( old = `@maxsize: '5MB'` new = `@Validation.Maximum` ) ( old = `@enum: 'A'` new = `enum {` )
                            ( old = `@texts: T` new = `localized <field>` )
                            ( old = `@virtual` new = `virtual <name>` ) ) INTO DATA(case).
      cl_abap_unit_assert=>assert_char_cp(
        act = error_text( VALUE #( ( `service S` ) ( `entity E as projection on t` ) ( `key id` ) ( case-old && ` a` ) ) )
        exp = |line 4: *is now written *{ case-new }*| ).
      cl_abap_unit_assert=>assert_char_cp(
        act = error_text( VALUE #( ( `service S` ) ( case-old ) ( `entity E as projection on t` ) ( `key id` ) ) )
        exp = |line 2: *is now written *{ case-new }*| ).
    ENDLOOP.
    " the former forms of annotations that keep their names
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on t` ) ( `@readonly a` ) )
                  expected = `line 3: Write @readonly to the right of the field` ).
    cl_abap_unit_assert=>assert_char_cp(
      act = error_text( VALUE #( ( `service S` ) ( `@restrict: grant READ` ) ( `entity E as projection on t` ) ) )
      exp = `line 2: *` ).
  ENDMETHOD.


  METHOD who_may_write.
    DATA(open) = one_entity( ).
    cl_abap_unit_assert=>assert_true( open-insertable ).
    cl_abap_unit_assert=>assert_true( open-updatable ).
    cl_abap_unit_assert=>assert_true( open-deletable ).
    DATA(closed) = one_entity( above = `@readonly` ).
    cl_abap_unit_assert=>assert_false( closed-insertable ).
    cl_abap_unit_assert=>assert_false( closed-updatable ).
    cl_abap_unit_assert=>assert_false( closed-deletable ).
    DATA(kept) = one_entity( above = `@Capabilities.DeleteRestrictions.Deletable: false` ).
    cl_abap_unit_assert=>assert_true( kept-insertable ).
    cl_abap_unit_assert=>assert_true( kept-updatable ).
    cl_abap_unit_assert=>assert_false( kept-deletable ).
    DATA(single) = one_entity( above = `@odata.singleton` ).
    cl_abap_unit_assert=>assert_false( single-insertable ).
    cl_abap_unit_assert=>assert_true( single-updatable ).
    cl_abap_unit_assert=>assert_false( single-deletable ).
    " @readonly wins, false switches an annotation off
    cl_abap_unit_assert=>assert_false( one_entity( above = `@readonly @Capabilities.InsertRestrictions.Insertable: true` )-insertable ).
    cl_abap_unit_assert=>assert_true( one_entity( above = `@readonly: false` )-insertable ).
    cl_abap_unit_assert=>assert_initial( one_entity( field = `a @readonly: false @mandatory: false` )-read_only ).
  ENDMETHOD.


  METHOD filter_text.
    TYPES: BEGIN OF ty_case,
             cap    TYPE string,
             filter TYPE string,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    LOOP AT VALUE ty_cases(
        ( cap = `createdBy = $user` filter = `createdBy eq $user` )
        ( cap = `a=1 and b<>2 or c != 3` filter = `a eq 1 and b ne 2 or c ne 3` )
        ( cap = `a < 1 and b <= 2 and c > 3 and d >= 4.5` filter = `a lt 1 and b le 2 and c gt 3 and d ge 4.5` )
        ( cap = `a is null and b IS NOT NULL` filter = `a eq null and b ne null` )
        ( cap = `region = $user.region` filter = `region in $user.region` )
        ( cap = `Order.Customer.city = 'a.b = c'` filter = `Order/Customer/city eq 'a.b = c'` )
        ( cap = `name = 'it''s <x> is null exists'` filter = `name eq 'it''s <x> is null exists'` )
        " what is $filter syntax stays
        ( cap = `not (Items/any(i: i/price gt 1.5)) and customer in $user.customers`
          filter = `not (Items/any(i: i/price gt 1.5)) and customer in $user.customers` ) ) INTO DATA(case).
      cl_abap_unit_assert=>assert_equals( exp = case-filter
                                          act = zcl_acap_parser=>filter_text( condition = case-cap line = 1 ) ).
    ENDLOOP.
  ENDMETHOD.


  METHOD restrictions.
    DATA(all) = one_entity( above = `@restrict: [{ grant: 'READ', to: 'any' }, { grant: ['UPDATE', approve], ` &&
                                    `to: ['ZOBJ AREA=demo TYPE=X', 'ZOTHER'], where: (a = 'x}]') }]` )-restrictions.
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( all ) ).
    cl_abap_unit_assert=>assert_initial( all[ 1 ]-object ).
    cl_abap_unit_assert=>assert_initial( all[ 1 ]-condition ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `UPDATE` ) ( `APPROVE` ) ) act = all[ 2 ]-events ).
    cl_abap_unit_assert=>assert_equals( exp = `zobj` act = all[ 2 ]-object ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `AREA=DEMO` ) ( `TYPE=X` ) ) act = all[ 2 ]-fields ).
    cl_abap_unit_assert=>assert_equals( exp = `zother` act = all[ 3 ]-object ).
    cl_abap_unit_assert=>assert_initial( all[ 3 ]-fields ).
    cl_abap_unit_assert=>assert_equals( exp = `a eq 'x}]'` act = all[ 3 ]-condition ).

    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `@requires: 'authenticated-user'` ) ( `service S` )
      ( `@(requires: ['ZOBJ AREA=demo', 'ZOTHER'])` ) ( `entity E as projection on t` ) ( `key id` )
      ( `@requires: 'ZRUN'` ) ( `action Run()` ) ) ).
    cl_abap_unit_assert=>assert_initial( declaration-requires[ 1 ]-object ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( declaration-entities[ 1 ]-requires ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `AREA=DEMO` ) ) act = declaration-entities[ 1 ]-requires[ 1 ]-fields ).
    cl_abap_unit_assert=>assert_equals( exp = `zrun` act = declaration-operations[ 1 ]-requires[ 1 ]-object ).
    expect_error( lines = VALUE #( ( `service S` ) ( `@requires: 'system-user'` ) ( `action Run()` ) )
                  expected = `line 2: Write: @requires: 'OBJECT FIELD=VALUE', or a list of them of which one is enough, not 'system-user'` ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity E as projection on t` ) ( `a @requires: 'Z'` ) )
                  expected = `line 3: @requires is written above the entity line` ).
    cl_abap_unit_assert=>assert_char_cp(
      act = error_text( VALUE #( ( `service S` ) ( `@restrict: [{ grant: '*', to: 'Z' }]` ) ( `action Run()` ) ) )
      exp = `line 2: An action takes @requires*` ).
  ENDMETHOD.


  METHOD user_interface.
    " the three ways to write one thing, over several lines
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `service S` ) ( `@title: 'The : entity, = // "E"'` ) ( `entity E as projection on t` ) ( `key id` )
      ( `a @Common.Label: 'A' @assert.range: [(0), _];` )
      ( `b @(title: 'B',` ) ( `     // a comment` ) ( `     description: 'It''s b', readonly)` )
      ( `c @assert: { format: 'x y' } @Common.ValueList: {` )
      ( `     CollectionPath: 'E',` )
      ( `     Parameters: [ { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: c, ValueListProperty: 'id' },` )
      ( `                   { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'a' } ] }` )
      ( `d enum { X = 'x' }` ) ) ).
    DATA(entity) = declaration-entities[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `The : entity, = // "E"` act = entity-labels[ field = `` ]-title ).
    cl_abap_unit_assert=>assert_equals( exp = `A` act = entity-labels[ field = `a` ]-title ).
    cl_abap_unit_assert=>assert_equals( exp = `B` act = entity-labels[ field = `b` ]-title ).
    cl_abap_unit_assert=>assert_equals( exp = `It's b` act = entity-labels[ field = `b` ]-description ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `b` ) ) act = entity-read_only ).
    cl_abap_unit_assert=>assert_equals( exp = `0` act = entity-ranges[ 1 ]-low ).
    cl_abap_unit_assert=>assert_true( entity-ranges[ 1 ]-low_exclusive ).
    cl_abap_unit_assert=>assert_initial( entity-ranges[ 1 ]-high ).
    cl_abap_unit_assert=>assert_equals( exp = `x y` act = entity-formats[ 1 ]-pattern ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( entity-value_lists[ 1 ]-parameters ) ).
    cl_abap_unit_assert=>assert_equals( exp = `DisplayOnly` act = entity-value_lists[ 1 ]-parameters[ 2 ]-type ).
    " an enum without @assert.range is not checked, as in CAP
    cl_abap_unit_assert=>assert_initial( entity-enums ).
  ENDMETHOD.


  METHOD etag_and_upsert.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `service S` ) ( `@upsert` ) ( `entity A as projection on zr_acaptestorder` ) ( `  key orderId` )
      ( `  ChangedAt @odata.etag;` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `changedat` act = declaration-entities[ 1 ]-etag ).
    cl_abap_unit_assert=>assert_true( declaration-entities[ 1 ]-upsert ).
    expect_error( lines = VALUE #( ( `service S` ) ( `entity A as projection on zr_acaptestorder` ) ( `@odata.etag` ) )
                  expected = `line 3: @odata.etag annotates nothing` ).
  ENDMETHOD.


  METHOD full_declaration.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `service Orders` )
      ( `@Capabilities.DeleteRestrictions.Deletable: false` )
      ( `@auth: { object: 'zacap_orders' }` )
      ( `@cds.search: { customer }` )
      ( `entity Orders as projection on ZR_ACAPTESTORDER` )
      ( `  key orderId;` )
      ( `  composition Items : Items[] on orderId = orderId;` )
      ( `  total @readonly; createdAt @Core.Computed;` )
      ( `  customer as buyer;` )
      ( `@readonly` )
      ( `entity Items as projection on zr_acaptestitem` )
      ( `  key orderId, itemNo` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = declaration-name ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( declaration-entities ) ).
    DATA(orders) = declaration-entities[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `Orders` act = orders-name ).
    cl_abap_unit_assert=>assert_equals( exp = `zr_acaptestorder` act = orders-source ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ) act = orders-keys ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `total` ) ( `createdat` ) ) act = orders-read_only ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `customer` ) ) act = orders-searchable ).
    cl_abap_unit_assert=>assert_equals( exp = `customer` act = orders-renames[ 1 ]-field ).
    cl_abap_unit_assert=>assert_equals( exp = `buyer` act = orders-renames[ 1 ]-prop ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = orders-insertable ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = orders-updatable ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = orders-deletable ).
    cl_abap_unit_assert=>assert_equals( exp = `zacap_orders` act = orders-auth ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = orders-compositions[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `Items` act = orders-compositions[ 1 ]-target ).
    cl_abap_unit_assert=>assert_equals( exp = `orderid` act = orders-compositions[ 1 ]-links[ 1 ]-parent_field ).
    cl_abap_unit_assert=>assert_equals( exp = `orderid` act = orders-compositions[ 1 ]-links[ 1 ]-child_field ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ( `itemno` ) )
                                        act = declaration-entities[ 2 ]-keys ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = declaration-entities[ 2 ]-insertable ).
  ENDMETHOD.


  METHOD comments_and_blanks.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `` )
      ( `// a plain comment` )
      ( `service S` )
      ( `   ` )
      ( `//` )
      ( `entity E as projection on t` )
      ( `  // another comment, not a directive` )
      ( `  key id` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( declaration-entities ) ).
    cl_abap_unit_assert=>assert_equals( exp = `id` act = declaration-entities[ 1 ]-keys[ 1 ] ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = declaration-entities[ 1 ]-line - 3 ).
  ENDMETHOD.


  METHOD keywords_ignore_case.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `SERVICE S` )
      ( `@UpSert` )
      ( `ENTITY E AS PROJECTION ON T` )
      ( `KEY ID` )
      ( `NAME @READONLY` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `t` act = declaration-entities[ 1 ]-source ).
    cl_abap_unit_assert=>assert_equals( exp = `id` act = declaration-entities[ 1 ]-keys[ 1 ] ).
    cl_abap_unit_assert=>assert_equals( exp = `name` act = declaration-entities[ 1 ]-read_only[ 1 ] ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = declaration-entities[ 1 ]-upsert ).
  ENDMETHOD.


  METHOD spacing_is_free.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `service   S` )
      ( `entity   E as  projection   on t` )
      ( `key  a ,b,  c` )
      ( `composition C:E on a=b` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a` ) ( `b` ) ( `c` ) )
                                        act = declaration-entities[ 1 ]-keys ).
    cl_abap_unit_assert=>assert_equals( exp = `a` act = declaration-entities[ 1 ]-compositions[ 1 ]-links[ 1 ]-parent_field ).
    cl_abap_unit_assert=>assert_equals( exp = `b` act = declaration-entities[ 1 ]-compositions[ 1 ]-links[ 1 ]-child_field ).
  ENDMETHOD.


  METHOD several_links.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `service S` )
      ( `entity E as projection on t` )
      ( `composition C : F on a = x, b = y` ) ) ).
    DATA(links) = declaration-entities[ 1 ]-compositions[ 1 ]-links.
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( links ) ).
    cl_abap_unit_assert=>assert_equals( exp = `b` act = links[ 2 ]-parent_field ).
    cl_abap_unit_assert=>assert_equals( exp = `y` act = links[ 2 ]-child_field ).
  ENDMETHOD.


  METHOD auth_and_managed.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `service S` ) ( `@auth: { object: 'zacap_a', area: 'demo', type: 'x' }` )
      ( `entity A as projection on zr_acaptestorder` ) ( `  key orderId` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `zacap_a` act = declaration-entities[ 1 ]-auth ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `AREA=DEMO` ) ( `TYPE=X` ) ) act = declaration-entities[ 1 ]-auth_ids ).
    declaration = zcl_acap_parser=>parse( VALUE #(
      ( `service S` ) ( `@auth.object: 'zacap_a' @auth.area: 'demo'` )
      ( `entity A as projection on zr_acaptestorder` ) ( `  key orderId` )
      ( `  customer @mandatory @Core.Immutable` ) ( `  total @mandatory` )
      ( `  createdAt @cds.on.insert: $now` ) ( `  CreatedBy @cds.on.insert: $user` )
      ( `  changedAt @cds.on.insert: $now @cds.on.update: $now` )
      ( `  changedBy @cds.on.insert: $user @cds.on.update: $user` ) ) ).
    DATA(entity) = declaration-entities[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `AREA=DEMO` ) ) act = entity-auth_ids ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `customer` ) ( `total` ) ) act = entity-required ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `customer` ) ) act = entity-immutable ).
    cl_abap_unit_assert=>assert_equals( exp = `createdby` act = entity-created_by ).
    cl_abap_unit_assert=>assert_equals( exp = `changedat` act = entity-changed_at ).
  ENDMETHOD.


  METHOD streams.
    DATA(declaration) = zcl_acap_parser=>parse( VALUE #(
      ( `service S` ) ( `entity A as projection on zacap_file` ) ( `key fileId` )
      ( `content @Core.ContentDisposition.Filename: FileName @Core.MediaType: mimeType;` ) ) ).
    DATA(stream) = declaration-entities[ 1 ]-streams[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `content` act = stream-field ).
    cl_abap_unit_assert=>assert_equals( exp = `mimetype` act = stream-media_type ).
    cl_abap_unit_assert=>assert_equals( exp = `filename` act = stream-file_name ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `a, b @Core.MediaType: m` ) )
                  expected = `line 3: Write one field per line to annotate it` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `content @Core.MediaType` ) )
                  expected = `line 3: Write: @Core.MediaType: <field>` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `content @Core.MediaType: 'image/png'` ) )
                  expected = `line 3: Write: @Core.MediaType: <field>` ).

    declaration = zcl_acap_parser=>parse( VALUE #(
      ( `service S` ) ( `entity A as projection on t` ) ( `key id` )
      ( `content @Core.AcceptableMediaTypes: ['Image/PNG', 'image/*', 'application/vnd.ms-excel'] @Validation.Maximum: '5MB'` &&
        ` @Core.MediaType: mimeType` ) ) ).
    stream = declaration-entities[ 1 ]-streams[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `image/png` ) ( `image/*` ) ( `application/vnd.ms-excel` ) )
                                        act = stream-accept ).
    cl_abap_unit_assert=>assert_equals( exp = 5242880 act = stream-max_size ).
    declaration = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `entity A as projection on t` ) ( `content @Validation.Maximum: '500kb'` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 512000 act = declaration-entities[ 1 ]-streams[ 1 ]-max_size ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `content @Core.AcceptableMediaTypes: ['pdf']` ) )
                  expected = `line 3: Write: @Core.AcceptableMediaTypes: ['type/subtype', 'type/*']; 'pdf' is neither` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `content @Validation.Maximum: 0` ) )
                  expected = `line 3: Write: @Validation.Maximum: '5MB', '500KB' or a number of bytes` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `content @Validation.Maximum: '9999MB'` ) )
                  expected = `line 3: @Validation.Maximum is larger than 2 GB` ).
  ENDMETHOD.


  METHOD error_text.
    TRY.
        zcl_acap_parser=>parse( lines ).
        cl_abap_unit_assert=>fail( `An error was expected` ).
      CATCH zcx_acap_declaration INTO DATA(error).
        result = error->get_text( ).
    ENDTRY.
  ENDMETHOD.


  METHOD expect_error.
    cl_abap_unit_assert=>assert_equals( exp = expected act = error_text( lines ) ).
  ENDMETHOD.


  METHOD errors.
    expect_error( lines = VALUE #( ( `entity A as projection on t` ) )
                  expected = `line 1: Declare the service first` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `service B` ) )
                  expected = `line 2: There is already a service` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `  frobnicate x` ) )
                  expected = `line 3: Unknown statement 'frobnicate'` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `key x` ) )
                  expected = `line 2: 'key' must come after an entity` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity 1x as projection on t` ) )
                  expected = `line 2: '1x' is not a valid entity name` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E t` ) )
                  expected = `line 2: Write: entity <Name> as projection on <table entity> [{ <field>, ... }] [excluding { <field>, ... }] [where <condition>]` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `entity E as projection on u` ) )
                  expected = `line 3: Entity E is declared twice` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `key a,` ) )
                  expected = `line 3: The key field list is empty or ends with a comma` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `key a b` ) )
                  expected = `line 3: Expected a comma before 'b'` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `composition C : F on a b` ) )
                  expected = `line 3: Write: composition <Name> : <entity> on <field> = <field>` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `composition C : F on a = b c = d` ) )
                  expected = `line 3: Expected a comma before 'c'` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `composition C : F on a = b,` ) )
                  expected = `line 3: The link list ends with a comma` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `a @upsert` ) )
                  expected = `line 3: @upsert is written above the entity line` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `@auth` ) ( `entity E as projection on t` ) )
                  expected = `line 2: Write: @auth: { object: 'OBJECT', FIELD: 'value', ... }` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `@auth: { object: 'z', actvt: '03' }` ) ( `entity E as projection on t` ) )
                  expected = `line 2: ACTVT is set by ACAP from the operation` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `@auth: { object: 'z', a: 'b', c: 'd', e: 'f', g: 'h' }` )
                                   ( `entity E as projection on t` ) )
                  expected = `line 2: @auth takes at most 3 fixed fields besides ACTVT` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `@assert.unique: [ a ]` ) ( `entity E as projection on t` ) )
                  expected = `line 2: Write: @assert.unique.<name>: [ <field>, ... ]` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `a @assert.range.message: 'x'` ) )
                  expected = `line 3: @assert.range.message needs @assert.range` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `a @assert.target` ) )
                  expected = `line 3: Write @assert.target behind an association` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `association B : C[] on a = b @assert.target` ) )
                  expected = `line 3: @assert.target is for an association to one entity` ).
    " an annotation must not pass as a comment: an @auth would be lost
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `// @auth z` ) )
                  expected = `line 3: Write annotations without //` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `a @cds.on.update: $now` ) )
                  expected = `line 3: a: @cds.on.update needs @cds.on.insert with the same value; ACAP fills the field on create too` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `a @cds.on.insert: $uuid` ) )
                  expected = `line 3: Write: @cds.on.insert: $now or $user` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `a @cds.on.insert: $now` ) ( `b @cds.on.insert: $now` ) )
                  expected = `line 4: b: a has the same @cds.on annotations; an entity has one such field` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `a @assert.range` ) )
                  expected = `line 3: @assert.range needs an enum { ... } or the limits [<min>, <max>]` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `a @title: 'x' b` ) )
                  expected = `line 3: Unexpected 'b' behind the annotations of a` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t @readonly` ) )
                  expected = `line 2: Write @readonly above the entity line` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `@cds.query.limit.default: 5` ) ( `entity E as projection on t` ) )
                  expected = `line 2: Write: @cds.query.limit: <number from 1 to 10000>, or { max: <number> }` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `@readonly` ) ( `composition C : F on a = b` ) )
                  expected = `line 3: @readonly cannot annotate composition` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `@readonly` ) ( `a` ) )
                  expected = `line 3: Write @readonly to the right of the field` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `@mandatory` ) ( `entity E as projection on t` ) )
                  expected = `line 2: @mandatory belongs to a field: write it to the right of the field` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `@cds.query.limit: 0` ) ( `entity E as projection on t` ) )
                  expected = `line 2: Write: @cds.query.limit: <number from 1 to 10000>, or { max: <number> }` ).
    expect_error( lines = VALUE #( ( `service A` ) ( `entity E as projection on t` ) ( `x @nonsense` ) )
                  expected = `line 3: Unknown annotation '@nonsense'` ).
    expect_error( lines = VALUE #( ( `service A` ) )
                  expected = `The declaration has no entity` ).
    expect_error( lines = VALUE #( ( `// nothing` ) )
                  expected = `The declaration has no service line` ).
  ENDMETHOD.

ENDCLASS.
