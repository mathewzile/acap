CLASS ltc_paths DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    DATA service TYPE zif_acap_model=>ty_service.
    METHODS setup RAISING cx_static_check.
    METHODS any_and_all FOR TESTING RAISING cx_static_check.
    METHODS nested_lambda FOR TESTING RAISING cx_static_check.
    METHODS through_association FOR TESTING RAISING cx_static_check.
    METHODS errors FOR TESTING.
    METHODS several_steps FOR TESTING RAISING cx_static_check.
    METHODS two_paths FOR TESTING RAISING cx_static_check.
    METHODS counts FOR TESTING RAISING cx_static_check.
    METHODS path_to_collection FOR TESTING RAISING cx_static_check.
    METHODS value_first FOR TESTING RAISING cx_static_check.
    METHODS where
      IMPORTING filter        TYPE string
                entity        TYPE string DEFAULT `Orders`
      RETURNING VALUE(result) TYPE zcl_acap_filter=>ty_filter
      RAISING   zcx_axp_http_error.
    METHODS expect_error
      IMPORTING filter TYPE string
                entity TYPE string DEFAULT `Orders`
                text   TYPE string.
ENDCLASS.


CLASS ltc_paths IMPLEMENTATION.

  METHOD setup.
    service = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ( `createdAt` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `association Order : Orders on orderId = orderId` )
        ( `composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
        ( `entity Notes as projection on zr_acaptestnote` ) ( `key orderId, itemNo, noteNo` )
        ( `association Item : Items on orderId = orderId, itemNo = itemNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
  ENDMETHOD.


  METHOD where.
    result = zcl_acap_filter=>parse( text = filter entity = service-entities[ name = entity ] service = service ).
  ENDMETHOD.


  METHOD value_first.
    " the same condition whichever side the value is written on
    cl_abap_unit_assert=>assert_equals( exp = where( filter = `quantity gt 1` entity = `Items` )
                                        act = where( filter = `1 lt quantity` entity = `Items` ) ).
    cl_abap_unit_assert=>assert_equals( exp = where( filter = `customer eq 'A'` )
                                        act = where( filter = `'A' eq customer` ) ).
    cl_abap_unit_assert=>assert_equals( exp = where( filter = `createdAt gt 2026-01-01T00:00:00Z` )
                                        act = where( filter = `2026-01-01T00:00:00Z lt createdAt` ) ).
  ENDMETHOD.


  METHOD several_steps.
    " Item/Order/orderId: two to-one steps, one sub-select inside the other
    DATA(path) = where( filter = `Item/Order/orderId eq 'A'` entity = `Notes` ).
    cl_abap_unit_assert=>assert_true( path-aliased ).
    cl_abap_unit_assert=>assert_equals(
      exp = `EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid AND c1~itemno = p~itemno AND ( `
         && `EXISTS ( SELECT c2~orderid FROM ZR_ACAPTESTORDER AS c2 WHERE c2~orderid = c1~orderid AND `
         && |( c2~orderid = { cl_abap_dyn_prg=>quote_str( `A` ) } ) ) ) )|
      act = path-where ).
    " a path inside a lambda starts at its variable
    cl_abap_unit_assert=>assert_equals(
      exp = `EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid AND ( `
         && `EXISTS ( SELECT c2~orderid FROM ZR_ACAPTESTNOTE AS c2 WHERE c2~orderid = c1~orderid AND c2~itemno = c1~itemno AND ( `
         && `EXISTS ( SELECT c3~orderid FROM ZR_ACAPTESTITEM AS c3 WHERE c3~orderid = c2~orderid AND c3~itemno = c2~itemno AND `
         && |( c3~itemno = { cl_abap_dyn_prg=>quote_str( `0001` ) } ) ) ) ) ) )|
      act = where( filter = `Items/any(i: i/Notes/any(n: n/Item/itemNo eq '0001'))` )-where ).
  ENDMETHOD.


  METHOD two_paths.
    " two properties reached through associations: both targets must exist
    DATA(both) = where( filter = `Item/itemNo eq Item/Order/orderId` entity = `Notes` ).
    cl_abap_unit_assert=>assert_equals(
      exp = `EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid AND c1~itemno = p~itemno AND ( `
         && `EXISTS ( SELECT c2~orderid FROM ZR_ACAPTESTITEM AS c2 WHERE c2~orderid = p~orderid AND c2~itemno = p~itemno AND ( `
         && `EXISTS ( SELECT c3~orderid FROM ZR_ACAPTESTORDER AS c3 WHERE c3~orderid = c2~orderid AND ( c1~itemno = c3~orderid ) ) ) ) ) )`
      act = both-where ).
  ENDMETHOD.


  METHOD counts.
    " the number of children: a scalar sub-select, on the right of the comparison
    DATA(more) = where( `Items/$count gt 2` ).
    cl_abap_unit_assert=>assert_true( more-aliased ).
    cl_abap_unit_assert=>assert_equals(
      exp = `2 < ( SELECT COUNT( * ) FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid )`
      act = more-where ).
    cl_abap_unit_assert=>assert_equals(
      exp = `2 < ( SELECT COUNT( * ) FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid )`
      act = where( `2 lt Items/$count` )-where ).
    cl_abap_unit_assert=>assert_equals(
      exp = `0 = ( SELECT COUNT( * ) FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid )`
      act = where( `Items/$count eq 0` )-where ).
    " inside a lambda, and after an association
    cl_abap_unit_assert=>assert_equals(
      exp = `EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid AND ( `
         && `0 < ( SELECT COUNT( * ) FROM ZR_ACAPTESTNOTE AS c2 WHERE c2~orderid = c1~orderid AND c2~itemno = c1~itemno ) ) )`
      act = where( `Items/any(i: i/Notes/$count gt 0)` )-where ).
    cl_abap_unit_assert=>assert_equals(
      exp = `EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTORDER AS c1 WHERE c1~orderid = p~orderid AND ( `
         && `1 < ( SELECT COUNT( * ) FROM ZR_ACAPTESTITEM AS c2 WHERE c2~orderid = c1~orderid ) ) )`
      act = where( filter = `Order/Items/$count gt 1` entity = `Items` )-where ).
  ENDMETHOD.


  METHOD path_to_collection.
    " the collection after an association
    DATA(any) = where( filter = `Order/Items/any(i: i/itemNo eq '0001')` entity = `Items` ).
    cl_abap_unit_assert=>assert_equals(
      exp = `EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTORDER AS c1 WHERE c1~orderid = p~orderid AND ( `
         && `EXISTS ( SELECT c2~orderid FROM ZR_ACAPTESTITEM AS c2 WHERE c2~orderid = c1~orderid AND `
         && |( c2~itemno = { cl_abap_dyn_prg=>quote_str( `0001` ) } ) ) ) )|
      act = any-where ).
  ENDMETHOD.


  METHOD expect_error.
    TRY.
        where( filter = filter entity = entity ).
        cl_abap_unit_assert=>fail( |{ filter }: an error was expected| ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = text ).
    ENDTRY.
  ENDMETHOD.


  METHOD any_and_all.
    DATA(any) = where( `Items/any(i: i/itemNo eq '0001')` ).
    cl_abap_unit_assert=>assert_true( any-aliased ).
    cl_abap_unit_assert=>assert_equals(
      exp = |EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid AND ( c1~itemno = { cl_abap_dyn_prg=>quote_str( `0001` ) } ) )|
      act = any-where ).
    " without a condition: there is any child
    cl_abap_unit_assert=>assert_equals(
      exp = `EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid )`
      act = where( `Items/any()` )-where ).
    " all: no child that fails the condition
    cl_abap_unit_assert=>assert_equals(
      exp = |NOT EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid AND NOT ( c1~itemno <> { cl_abap_dyn_prg=>quote_str( `0001` ) } ) )|
      act = where( `Items/all(i: i/itemNo ne '0001')` )-where ).
    " no space after the colon, and an outer property inside is read as p
    cl_abap_unit_assert=>assert_equals(
      exp = `EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid AND ( c1~orderid = p~orderid ) )`
      act = where( `Items/any(i:i/orderId eq orderId)` )-where ).
    " the rest of the filter keeps its plain names
    cl_abap_unit_assert=>assert_equals(
      exp = |( orderid = { cl_abap_dyn_prg=>quote_str( `A` ) } AND EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid ) )|
      act = where( `orderId eq 'A' and Items/any()` )-where ).
  ENDMETHOD.


  METHOD nested_lambda.
    DATA(nested) = where( `Items/any(i: i/Notes/any(n: n/noteNo eq '1'))` ).
    cl_abap_unit_assert=>assert_equals(
      exp = `EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTITEM AS c1 WHERE c1~orderid = p~orderid AND `
         && `( EXISTS ( SELECT c2~orderid FROM ZR_ACAPTESTNOTE AS c2 WHERE c2~orderid = c1~orderid AND c2~itemno = c1~itemno AND `
         && |( c2~noteno = { cl_abap_dyn_prg=>quote_str( `1` ) } ) ) ) )|
      act = nested-where ).
  ENDMETHOD.


  METHOD through_association.
    DATA(through) = where( filter = `Order/orderId eq 'A'` entity = `Items` ).
    cl_abap_unit_assert=>assert_true( through-aliased ).
    cl_abap_unit_assert=>assert_equals(
      exp = |EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTORDER AS c1 WHERE c1~orderid = p~orderid AND ( c1~orderid = { cl_abap_dyn_prg=>quote_str( `A` ) } ) )|
      act = through-where ).
    cl_abap_unit_assert=>assert_equals(
      exp = |EXISTS ( SELECT c1~orderid FROM ZR_ACAPTESTORDER AS c1 WHERE c1~orderid = p~orderid AND ( c1~orderid LIKE { cl_abap_dyn_prg=>quote_str( `A%` ) } ESCAPE '#' ) )|
      act = where( filter = `startswith(Order/orderId,'A')` entity = `Items` )-where ).
  ENDMETHOD.


  METHOD errors.
    expect_error( filter = `Items/any(i: x/itemNo eq '0001')` text = `*no navigation property x*` ).
    expect_error( filter = `Items/all()` text = `*all needs a variable*` ).
    expect_error( filter = `Items/effort eq 1` text = `*is a collection*` ).
    expect_error( filter = `Nothing/any()` text = `*no collection Nothing*` ).
    expect_error( filter = `Items/any(i i/itemNo eq '1')` text = `*no variable*` ).
    expect_error( filter = `Order/any()` entity = `Items` text = `*single entity*` ).
    expect_error( filter = `Order/nope eq 1` entity = `Items` text = `*has no property nope*` ).
    expect_error( filter = `Items/any(i: i/nope eq 1)` text = `*no property nope*` ).
    expect_error( filter = `Items/any(i: Items/any(i: i/itemNo eq '1'))` text = `*used twice*` ).
  ENDMETHOD.

ENDCLASS.


CLASS ltc_filter DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    DATA entity TYPE zif_acap_model=>ty_entity.
    METHODS setup.
    METHODS comparisons FOR TESTING RAISING cx_static_check.
    METHODS logic FOR TESTING RAISING cx_static_check.
    METHODS text_functions FOR TESTING RAISING cx_static_check.
    METHODS in_operator FOR TESTING RAISING cx_static_check.
    METHODS literals_by_type FOR TESTING RAISING cx_static_check.
    METHODS host_variables FOR TESTING RAISING cx_static_check.
    METHODS long_strings FOR TESTING RAISING cx_static_check.
    METHODS guid_values FOR TESTING RAISING cx_static_check.
    METHODS booleans FOR TESTING RAISING cx_static_check.
    METHODS null_values FOR TESTING RAISING cx_static_check.
    METHODS syntax_errors FOR TESTING.
    METHODS type_errors FOR TESTING.
    METHODS not_implemented FOR TESTING.
    METHODS expressions FOR TESTING RAISING cx_static_check.
    METHODS injection FOR TESTING RAISING cx_static_check.
    METHODS where
      IMPORTING filter        TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS expect_error
      IMPORTING filter TYPE string
                status TYPE i.
ENDCLASS.


CLASS ltc_filter IMPLEMENTATION.

  METHOD setup.
    entity = VALUE #(
      name   = `Types`
      fields = VALUE #(
        ( name = `name`    prop = `name`   edm = `Edm.String` length = 20 type_kind = cl_abap_typedescr=>typekind_char )
        ( name = `itemNo` prop = `itemNo` edm = `Edm.String` length = 4 type_kind = cl_abap_typedescr=>typekind_num )
        ( name = `counti` prop = `countI` edm = `Edm.Int32` )
        ( name = `big`     prop = `big`    edm = `Edm.Int64` )
        ( name = `amount`  prop = `amount` edm = `Edm.Decimal` )
        ( name = `born`    prop = `born`   edm = `Edm.Date` )
        ( name = `alarm`   prop = `alarm`  edm = `Edm.TimeOfDay` )
        ( name = `stamp`   prop = `stamp`  edm = `Edm.DateTimeOffset` )
        ( name = `uuid`    prop = `uuid`   edm = `Edm.Guid` )
        ( name = `flag`    prop = `flag`   edm = `Edm.Boolean` type_kind = cl_abap_typedescr=>typekind_char length = 1 ) ) ).
  ENDMETHOD.


  METHOD booleans.
    " a flag column holds X for true and a space for false
    cl_abap_unit_assert=>assert_equals( exp = `flag = 'X'` act = where( `flag eq true` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `flag = ' '` act = where( `flag eq false` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `flag <> 'X'` act = where( `flag ne true` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `flag = 'X'` act = where( `true eq flag` ) ).
    " the property alone is a condition
    cl_abap_unit_assert=>assert_equals( exp = `flag = 'X'` act = where( `flag` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `NOT ( flag = 'X' )` act = where( `not flag` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( flag = 'X' AND counti = 1 )` act = where( `flag and countI eq 1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( counti = 1 OR flag = 'X' )` act = where( `countI eq 1 or flag` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( counti = 1 AND NOT ( flag = 'X' ) )` act = where( `countI eq 1 and not flag` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `flag = 'X'` act = where( `(flag)` ) ).
    expect_error( filter = `flag gt true` status = 400 ).
    expect_error( filter = `flag eq 1` status = 400 ).
    expect_error( filter = `flag eq 'X'` status = 400 ).
    expect_error( filter = `countI eq true` status = 400 ).
    expect_error( filter = `name` status = 400 ).
  ENDMETHOD.


  METHOD where.
    result = zcl_acap_filter=>parse( text = filter entity = entity )-where.
  ENDMETHOD.


  METHOD expect_error.
    TRY.
        zcl_acap_filter=>parse( text = filter entity = entity ).
        cl_abap_unit_assert=>fail( |{ filter }: an error was expected| ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = status act = error->status msg = filter ).
    ENDTRY.
  ENDMETHOD.


  METHOD comparisons.
    cl_abap_unit_assert=>assert_equals( exp = `counti = 5` act = where( `countI eq 5` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `counti <> -5` act = where( `countI ne -5` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `counti > 5` act = where( `countI gt 5` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `counti >= 5` act = where( `countI ge 5` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `counti < 5` act = where( `countI lt 5` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `counti <= 5` act = where( `countI le 5` ) ).
    " the property may be on either side; the database wants it on the left
    cl_abap_unit_assert=>assert_equals( exp = `counti > 5` act = where( `5 lt countI` ) ).
    " two properties
    cl_abap_unit_assert=>assert_equals( exp = `counti = p~counti` act = where( `countI eq countI` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |name = { cl_abap_dyn_prg=>quote_str( `a b` ) }| act = where( `name eq 'a b'` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `big = 9007199254740993` act = where( `big eq 9007199254740993` ) ).
  ENDMETHOD.


  METHOD logic.
    cl_abap_unit_assert=>assert_equals( exp = `( counti = 1 AND counti = 2 )` act = where( `countI eq 1 and countI eq 2` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( counti = 1 OR counti = 2 )` act = where( `countI eq 1 or countI eq 2` ) ).
    " and binds tighter than or
    cl_abap_unit_assert=>assert_equals( exp = `( counti = 1 OR ( counti = 2 AND counti = 3 ) )`
                                        act = where( `countI eq 1 or countI eq 2 and countI eq 3` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( ( counti = 1 OR counti = 2 ) AND counti = 3 )`
                                        act = where( `(countI eq 1 or countI eq 2) and countI eq 3` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `NOT ( counti = 1 )` act = where( `not countI eq 1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `NOT ( ( counti = 1 OR counti = 2 ) )` act = where( `not (countI eq 1 or countI eq 2)` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `counti = 5` act = where( `  (  countI   eq   5 ) ` ) ).
  ENDMETHOD.


  METHOD text_functions.
    cl_abap_unit_assert=>assert_equals( exp = |name LIKE { cl_abap_dyn_prg=>quote_str( `%ab%` ) } ESCAPE '#'|
                                        act = where( `contains(name,'ab')` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |name LIKE { cl_abap_dyn_prg=>quote_str( `ab%` ) } ESCAPE '#'|
                                        act = where( `startswith(name,'ab')` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |name LIKE { cl_abap_dyn_prg=>quote_str( `%ab` ) } ESCAPE '#'|
                                        act = where( `endswith(name,'ab')` ) ).
    " the wildcards of LIKE lose their meaning
    cl_abap_unit_assert=>assert_equals( exp = |name LIKE { cl_abap_dyn_prg=>quote_str( `%a#%b#_c##%` ) } ESCAPE '#'|
                                        act = where( `contains(name,'a%b_c#')` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |lower( name ) LIKE { cl_abap_dyn_prg=>quote_str( `%ab%` ) } ESCAPE '#'|
                                        act = where( `contains(tolower(name),tolower('AB'))` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |upper( name ) = { cl_abap_dyn_prg=>quote_str( `AB` ) }|
                                        act = where( `toupper(name) eq 'AB'` ) ).
  ENDMETHOD.


  METHOD in_operator.
    cl_abap_unit_assert=>assert_equals( exp = |name IN ( { cl_abap_dyn_prg=>quote_str( `a` ) }, { cl_abap_dyn_prg=>quote_str( `b c` ) } )|
                                        act = where( `name in ('a','b c')` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `counti IN ( 1, 2, 3 )` act = where( `countI in (1, 2,3)` ) ).
  ENDMETHOD.


  METHOD literals_by_type.
    cl_abap_unit_assert=>assert_equals( exp = |born = { cl_abap_dyn_prg=>quote_str( `20261231` ) }| act = where( `born eq 2026-12-31` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |alarm >= { cl_abap_dyn_prg=>quote_str( `203000` ) }| act = where( `alarm ge 20:30` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |alarm = { cl_abap_dyn_prg=>quote_str( `203059` ) }| act = where( `alarm eq 20:30:59` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `amount > 3` act = where( `amount gt 3` ) ).
    " an apostrophe inside a string is written twice
    cl_abap_unit_assert=>assert_equals( exp = |name = { cl_abap_dyn_prg=>quote_str( `O'Neil` ) }| act = where( `name eq 'O''Neil'` ) ).
  ENDMETHOD.


  METHOD host_variables.
    DATA(filter) = zcl_acap_filter=>parse( text = `amount gt 3.5 and amount lt -0.25 and stamp ge 2026-01-02T03:04:05.5Z and stamp lt 2026-01-02T04:00Z`
                                           entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = `( ( ( amount > @d1 AND amount < @d2 ) AND stamp >= @u1 ) AND stamp < @u2 )` act = filter-where ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( filter-numbers ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '-0.25' ) act = filter-numbers[ 2 ] ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( filter-stamps ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV utclong( '2026-01-02 03:04:05.5000000' ) act = filter-stamps[ 1 ] ).
    cl_abap_unit_assert=>assert_equals( exp = CONV utclong( '2026-01-02 04:00:00.0000000' ) act = filter-stamps[ 2 ] ).
  ENDMETHOD.


  METHOD long_strings.
    " 21 characters cannot be equal to anything in a field of 20
    DATA(long) = `'123456789012345678901'`.
    cl_abap_unit_assert=>assert_equals( exp = `1 = 0` act = where( |name eq { long }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `1 = 1` act = where( |name ne { long }| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `1 = 0` act = where( |contains(name,{ long })| ) ).
    expect_error( filter = |name gt { long }| status = 400 ).
  ENDMETHOD.


  METHOD syntax_errors.
    expect_error( filter = `` status = 400 ).
    expect_error( filter = `countI` status = 400 ).
    expect_error( filter = `countI gt` status = 400 ).
    expect_error( filter = `countI foo 1` status = 400 ).
    expect_error( filter = `nope eq 1` status = 400 ).
    expect_error( filter = `name eq 'a` status = 400 ).
    expect_error( filter = `(countI eq 1` status = 400 ).
    expect_error( filter = `countI eq 1)` status = 400 ).
    expect_error( filter = `countI eq 1 and` status = 400 ).
    expect_error( filter = `countI eq 1 countI eq 2` status = 400 ).
    expect_error( filter = `1 eq 1` status = 400 ).
    expect_error( filter = `in ('a')` status = 501 ).
    expect_error( filter = `name in ()` status = 400 ).
    expect_error( filter = `name in ('a'` status = 400 ).
    expect_error( filter = `name in (count_i)` status = 400 ).
    expect_error( filter = `count_i eq 1` status = 400 ).
    expect_error( filter = repeat( val = `(` occ = 30 ) && `count_i eq 1` && repeat( val = `)` occ = 30 ) status = 400 ).
    expect_error( filter = repeat( val = `a` occ = 5000 ) status = 400 ).
  ENDMETHOD.


  METHOD guid_values.
    " written without quotes as in CAP; quotes work too; case and dashes are normalised for the column
    DATA(expected) = |uuid = { cl_abap_dyn_prg=>quote_str( `1B2C3D4E000040008000123456789ABC` ) }|.
    cl_abap_unit_assert=>assert_equals( exp = expected act = where( `uuid eq 1b2c3d4e-0000-4000-8000-123456789abc` ) ).
    cl_abap_unit_assert=>assert_equals( exp = expected act = where( `uuid eq '1B2C3D4E-0000-4000-8000-123456789ABC'` ) ).
    cl_abap_unit_assert=>assert_equals( exp = expected act = where( `1b2c3d4e-0000-4000-8000-123456789abc eq uuid` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = |uuid IN ( { cl_abap_dyn_prg=>quote_str( `1B2C3D4E000040008000123456789ABC` ) }, { cl_abap_dyn_prg=>quote_str( `00000000000000000000000000000001` ) } )|
      act = where( `uuid in (1b2c3d4e-0000-4000-8000-123456789abc,00000000-0000-0000-0000-000000000001)` ) ).
  ENDMETHOD.


  METHOD null_values.
    " null is what the JSON shows as null: an initial date or timestamp; for the other types the column cannot hold null
    cl_abap_unit_assert=>assert_equals( exp = `counti IS NULL` act = where( `countI eq null` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `counti IS NULL` act = where( `null eq countI` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `NOT ( counti IS NULL )` act = where( `countI ne null` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( born IS NULL OR born = '00000000' )` act = where( `born eq null` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `NOT ( ( born IS NULL OR born = '00000000' ) )` act = where( `born ne null` ) ).
    DATA(filter) = zcl_acap_filter=>parse( text = `stamp eq null` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = `( stamp IS NULL OR stamp = @u1 )` act = filter-where ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( filter-stamps ) ).
    cl_abap_unit_assert=>assert_initial( filter-stamps[ 1 ] ).
    cl_abap_unit_assert=>assert_equals( exp = `( counti IS NULL AND name = ` && cl_abap_dyn_prg=>quote_str( `a` ) && ` )`
                                        act = where( `countI eq null and name eq 'a'` ) ).
    expect_error( filter = `countI gt null` status = 400 ).
    expect_error( filter = `null eq null` status = 400 ).
    expect_error( filter = `'a' eq null` status = 400 ).
  ENDMETHOD.


  METHOD type_errors.
    expect_error( filter = `countI eq 'x'` status = 400 ).
    expect_error( filter = `countI eq 1.5` status = 400 ).
    expect_error( filter = `countI eq 12345678901234567890` status = 400 ).
    expect_error( filter = `name eq 5` status = 400 ).
    expect_error( filter = `name eq true` status = 400 ).
    expect_error( filter = `born eq 'x'` status = 400 ).
    expect_error( filter = `born eq 2026-13-45` status = 400 ).
    expect_error( filter = `born eq 2026-02-30` status = 400 ).
    expect_error( filter = `alarm eq 25:00` status = 400 ).
    expect_error( filter = `stamp eq 2026-01-02` status = 400 ).
    expect_error( filter = `stamp eq 2026-01-02T00:00:00+02:00` status = 400 ).
    expect_error( filter = `itemNo eq 'ab'` status = 400 ).
    expect_error( filter = `countI eq name` status = 400 ).
    expect_error( filter = `contains(countI,'1')` status = 400 ).
    expect_error( filter = `contains(name,5)` status = 400 ).
    expect_error( filter = `contains('a',name)` status = 400 ).
    expect_error( filter = `tolower(countI) eq 'x'` status = 400 ).
    expect_error( filter = `amount gt 1.1 and amount gt 1.2 and amount gt 1.3 and amount gt 1.4 and amount gt 1.5` status = 400 ).
    expect_error( filter = `stamp gt 2026-01-01T00:00Z and stamp gt 2026-01-02T00:00Z and stamp gt 2026-01-03T00:00Z and stamp gt 2026-01-04T00:00Z and stamp gt 2026-01-05T00:00Z` status = 400 ).
  ENDMETHOD.


  METHOD not_implemented.
    expect_error( filter = `uuid eq 1` status = 400 ).
    expect_error( filter = `uuid eq 'not-a-guid'` status = 400 ).
    expect_error( filter = `matchesPattern(name,'a')` status = 501 ).
    expect_error( filter = `time(born) eq 01:00` status = 400 ).
    expect_error( filter = `case(countI eq 1:'a',true:2) eq 'a'` status = 400 ).
    expect_error( filter = `case(countI:'a') eq 'a'` status = 400 ).
    expect_error( filter = `date(born) eq 2026-01-01` status = 400 ).
    expect_error( filter = `date(stamp) eq 2026-02-30` status = 400 ).
    expect_error( filter = `floor(countI) has 1` status = 501 ).
  ENDMETHOD.


  METHOD expressions.
    " arithmetic: an expression reads the entity as p; a number with decimals is a host variable
    cl_abap_unit_assert=>assert_equals( exp = `( p~counti + 1 ) > 3` act = where( `countI add 1 gt 3` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( p~counti + ( p~counti * 2 ) ) = 3` act = where( `countI add countI mul 2 eq 3` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( ( p~counti + 1 ) * 2 ) = 4` act = where( `(countI add 1) mul 2 eq 4` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `div( p~counti, 2 ) = 1` act = where( `countI div 2 eq 1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `mod( p~counti, 2 ) = 0` act = where( `countI mod 2 eq 0` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `division( p~counti, 2, 6 ) > @d1` act = where( `countI divby 2 gt 1.5` ) ).
    " the expression goes to the left; a column or expression on the right is moved over
    cl_abap_unit_assert=>assert_equals( exp = `( p~counti + 1 ) > 3` act = where( `3 lt countI add 1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( ( p~counti + 1 ) ) - ( p~big ) < 0` act = where( `countI add 1 lt big` ) ).
    " text, date and number functions
    cl_abap_unit_assert=>assert_equals( exp = `length( p~name ) > 3` act = where( `length(name) gt 3` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |( instr( p~name, 'a' ) - 1 ) = 0| act = where( `indexof(name,'a') eq 0` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |substring( p~name, 2, length( p~name ) ) = { cl_abap_dyn_prg=>quote_str( `b` ) }|
                                        act = where( `substring(name,1) eq 'b'` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `extract_year( p~born ) = 2026` act = where( `year(born) eq 2026` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `extract_hour( p~stamp ) < 12` act = where( `hour(stamp) lt 12` ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `case when p~amount >= 0 then floor( p~amount + cast( '0.5' as dec( 2, 1 ) ) ) else ceil( p~amount - cast( '0.5' as dec( 2, 1 ) ) ) end = 10`
      act = where( `round(amount) eq 10` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |concat_with_space( 'A', p~name, 1 ) = { cl_abap_dyn_prg=>quote_str( `A x` ) }|
                                        act = where( `concat('A ',name) eq 'A x'` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |concat( p~name, 'x' ) LIKE { cl_abap_dyn_prg=>quote_str( `%ab%` ) } ESCAPE '#'|
                                        act = where( `contains(concat(name,'x'),'ab')` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `utcl_current( ) > p~stamp` act = where( `now() gt stamp` ) ).
    " the type is known: isof is the same for every row
    cl_abap_unit_assert=>assert_equals( exp = `1 = 1` act = where( `isof(countI,Edm.Int32)` ) ).
    " a $compute property
    DATA(computed) = zcl_acap_filter=>compute( text = `countI mul 2 as twice,countI gt 1 as more` entity = entity ).
    cl_abap_unit_assert=>assert_equals( exp = `cast( ( p~counti * 2 ) as int8 )` act = computed[ 1 ]-sql ).
    cl_abap_unit_assert=>assert_equals( exp = `case when p~counti > 1 then 'X' else ' ' end` act = computed[ 2 ]-sql ).
    cl_abap_unit_assert=>assert_equals( exp = `Edm.Boolean` act = computed[ 2 ]-edm ).
    DATA(filter) = zcl_acap_filter=>parse( text = `twice gt 4 and more` entity = entity computed = computed ).
    cl_abap_unit_assert=>assert_equals(
      exp = |( cast( ( p~counti * 2 ) as int8 ) > 4 AND case when p~counti > 1 then 'X' else ' ' end = 'X' )|
      act = filter-where ).
    expect_error( filter = `name add 1 gt 0` status = 400 ).
    expect_error( filter = `year(name) eq 1` status = 400 ).
  ENDMETHOD.


  METHOD injection.
    " whatever is in a string stays in the string
    DATA(clause) = where( `name eq 'x'' or ''1''=''1'` ).
    cl_abap_unit_assert=>assert_equals( exp = |name = { cl_abap_dyn_prg=>quote_str( `x' or '1'='1` ) }| act = clause ).
    clause = where( `name eq 'a` && '`' && ` or name <> ` && '`' && `'` ).
    cl_abap_unit_assert=>assert_equals( exp = |name = { cl_abap_dyn_prg=>quote_str( `a` && '`' && ` or name <> ` && '`' ) }| act = clause ).
    " nothing but properties of the model reaches the SQL as a name
    expect_error( filter = `name eq 'a'; delete from zr_acaptestorder` status = 400 ).
    expect_error( filter = `countI eq 1 or 1 eq 1` status = 400 ).
    expect_error( filter = `name like 'a%'` status = 400 ).
    expect_error( filter = `sy-uname eq 'X'` status = 400 ).
    expect_error( filter = `zr_acaptestorder~orderid eq 'X'` status = 400 ).
    expect_error( filter = `name eq 'a' -- comment` status = 400 ).
    expect_error( filter = `(select 1 from t)` status = 400 ).
  ENDMETHOD.

ENDCLASS.
