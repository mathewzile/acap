CLASS ltc_query DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    DATA entity TYPE zif_acap_model=>ty_entity.
    METHODS setup RAISING cx_static_check.
    METHODS where_clause FOR TESTING RAISING cx_static_check.
    METHODS injection FOR TESTING RAISING cx_static_check.
    METHODS wrong_key_types FOR TESTING.
    METHODS order_clause FOR TESTING RAISING cx_static_check.
    METHODS order_through_association FOR TESTING RAISING cx_static_check.
    METHODS order_levels_and_counts FOR TESTING RAISING cx_static_check.
    METHODS float_and_binary_keys FOR TESTING RAISING cx_static_check.
    METHODS qualified_conditions FOR TESTING RAISING cx_static_check.
    METHODS key_texts FOR TESTING.
    METHODS link_condition FOR TESTING RAISING cx_static_check.
    METHODS link_blocks FOR TESTING RAISING cx_static_check.
    METHODS combine_and_inject FOR TESTING.
    METHODS guid_key FOR TESTING RAISING cx_static_check.
    METHODS status_of
      IMPORTING key           TYPE zif_acap_url=>ty_key
      RETURNING VALUE(result) TYPE i.
ENDCLASS.


CLASS ltc_query IMPLEMENTATION.

  METHOD setup.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    entity = service-entities[ 1 ].
  ENDMETHOD.


  METHOD status_of.
    TRY.
        zcl_acap_query=>sql_literal( field = entity-fields[ name = key-field ] key = key ).
      CATCH zcx_axp_http_error INTO DATA(error).
        result = error->status.
    ENDTRY.
  ENDMETHOD.


  METHOD where_clause.
    cl_abap_unit_assert=>assert_equals(
      exp = `orderid = ` && '`A1`' && ` AND itemno = ` && '`0002`'
      act = zcl_acap_query=>where_key(
              entity = entity
              keys   = VALUE #( ( field = `orderid` literal = `A1` is_string = abap_true )
                                ( field = `itemno` literal = `0002` is_string = abap_true ) ) ) ).
  ENDMETHOD.


  METHOD injection.
    " the literal is a string in backquotes; a backquote in the value is doubled, so it cannot end the literal early
    DATA(field) = entity-fields[ name = `product` ].
    cl_abap_unit_assert=>assert_equals(
      exp = '`x'' OR ''1''=''1`'
      act = zcl_acap_query=>sql_literal( field = field key = VALUE #( field = `product` literal = `x' OR '1'='1` is_string = abap_true ) ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = '`a``b`'
      act = zcl_acap_query=>sql_literal( field = field key = VALUE #( field = `product` literal = `a``b` is_string = abap_true ) ) ).
  ENDMETHOD.


  METHOD wrong_key_types.
    " too long for orderId (10), not digits for itemNo, unquoted string, quoted number
    cl_abap_unit_assert=>assert_equals( exp = 404 act = status_of( VALUE #( field = `orderid` literal = `01234567890` is_string = abap_true ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 404 act = status_of( VALUE #( field = `itemno` literal = `ab` is_string = abap_true ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 400 act = status_of( VALUE #( field = `orderid` literal = `1` is_string = abap_false ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 400 act = status_of( VALUE #( field = `quantity` literal = `1` is_string = abap_true ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 400 act = status_of( VALUE #( field = `quantity` literal = `1 OR 1=1` is_string = abap_false ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status_of( VALUE #( field = `quantity` literal = `-12` is_string = abap_false ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status_of( VALUE #( field = `price` literal = `1.5` is_string = abap_false ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 400 act = status_of( VALUE #( field = `price` literal = `1.5 OR 1=1` is_string = abap_false ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 400 act = status_of( VALUE #( field = `price` literal = `1.5` is_string = abap_true ) ) ).
  ENDMETHOD.


  METHOD order_clause.
    cl_abap_unit_assert=>assert_equals( exp = `orderid ASCENDING, itemno ASCENDING`
                                        act = zcl_acap_query=>order_by( entity = entity orderby = VALUE #( ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `product DESCENDING, orderid ASCENDING, itemno ASCENDING`
                                        act = zcl_acap_query=>order_by( entity  = entity
                                                                       orderby = VALUE #( ( field = `product` descending = abap_true ) ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `itemno DESCENDING, orderid ASCENDING`
                                        act = zcl_acap_query=>order_by( entity  = entity
                                                                       orderby = VALUE #( ( field = `itemno` descending = abap_true ) ) ) ).
  ENDMETHOD.


  METHOD order_through_association.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `association Order : Orders on orderId = orderId` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(items) = service-entities[ name = `Items` ].
    DATA(orderby) = VALUE zif_acap_url=>ty_orders( ( via = `Order` field = `customer` descending = abap_true ) ( field = `itemno` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `o1~customer DESCENDING, p~itemno ASCENDING, p~orderid ASCENDING`
                                        act = zcl_acap_query=>order_by( entity = items orderby = orderby service = service ) ).
    cl_abap_unit_assert=>assert_equals( exp = ` LEFT OUTER JOIN ZR_ACAPTESTORDER AS o1 ON o1~orderid = p~orderid`
                                        act = zcl_acap_query=>joins( entity = items orderby = orderby service = service ) ).
    cl_abap_unit_assert=>assert_initial( zcl_acap_query=>joins( entity = items orderby = VALUE #( ( field = `itemno` ) ) service = service ) ).
    TRY.
        zcl_acap_query=>order_by( entity = items orderby = VALUE #( ( via = `Order` field = `nope` ) ) service = service ).
        cl_abap_unit_assert=>fail( `an unknown property must be refused` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
    ENDTRY.
  ENDMETHOD.


  METHOD order_levels_and_counts.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `association Order : Orders on orderId = orderId` )
        ( `composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
        ( `entity Notes as projection on zr_acaptestnote` ) ( `key orderId, itemNo, noteNo` )
        ( `association Item : Items on orderId = orderId, itemNo = itemNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(notes) = service-entities[ name = `Notes` ].
    " two levels: one join inside the other, the second joined to the alias of the first
    DATA(deep) = VALUE zif_acap_url=>ty_orders( ( via = `Item/Order` field = `customer` ) ( via = `Item` field = `product` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `o2~customer ASCENDING, o1~product ASCENDING, p~orderid ASCENDING, p~itemno ASCENDING, p~noteno ASCENDING`
                                        act = zcl_acap_query=>order_by( entity = notes orderby = deep service = service ) ).
    cl_abap_unit_assert=>assert_equals( exp = ` LEFT OUTER JOIN ZR_ACAPTESTITEM AS o1 ON o1~orderid = p~orderid AND o1~itemno = p~itemno`
                                           && ` LEFT OUTER JOIN ZR_ACAPTESTORDER AS o2 ON o2~orderid = o1~orderid`
                                        act = zcl_acap_query=>joins( entity = notes orderby = deep service = service ) ).
    TRY.
        zcl_acap_query=>order_by( entity = notes orderby = VALUE #( ( via = `Nope` field = `customer` ) ) service = service ).
        cl_abap_unit_assert=>fail( `an unknown association must be refused` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
    ENDTRY.
  ENDMETHOD.


  METHOD float_and_binary_keys.
    DATA(double) = VALUE zif_acap_model=>ty_field( name = `ratio` prop = `ratio` edm = `Edm.Double` ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_dyn_prg=>quote_str( `1.5E3` )
      act = zcl_acap_query=>sql_literal( field = double key = VALUE #( literal = `1.5E3` ) ) ).
    DATA(binary) = VALUE zif_acap_model=>ty_field( name = `uuid` prop = `uuid` edm = `Edm.Binary` length = 3 ).
    " AQID is 01 02 03; the - and _ of base64url stand for + and /; padding may be left out or written
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_dyn_prg=>quote_str( `010203` )
      act = zcl_acap_query=>sql_literal( field = binary key = VALUE #( literal = `binary'AQID'` ) ) ).
    binary-length = 2.
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_dyn_prg=>quote_str( `FBFF` )
      act = zcl_acap_query=>sql_literal( field = binary key = VALUE #( literal = `binary'-_8'` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_dyn_prg=>quote_str( `FBFF` )
      act = zcl_acap_query=>sql_literal( field = binary key = VALUE #( literal = `binary'-_8='` ) ) ).
    " a value the column cannot hold names no entity; text that is no value is a bad request
    TRY.
        zcl_acap_query=>sql_literal( field = binary key = VALUE #( literal = `binary'AQID'` ) ).
        cl_abap_unit_assert=>fail( `3 bytes do not fit a column of 2` ).
      CATCH zcx_axp_http_error INTO DATA(too_long).
        cl_abap_unit_assert=>assert_equals( exp = 404 act = too_long->status ).
    ENDTRY.
    TRY.
        zcl_acap_query=>sql_literal( field = binary key = VALUE #( literal = `AQID` ) ).
        cl_abap_unit_assert=>fail( `binary needs its quotes` ).
      CATCH zcx_axp_http_error INTO DATA(unquoted).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = unquoted->status ).
    ENDTRY.
    " the database takes both literals for the columns of the types table
    DATA(float_where) = |ratio = { zcl_acap_query=>sql_literal( field = double key = VALUE #( literal = `1.5` ) ) }|.
    DATA(raw_where) = `uuid = '000102030405060708090A0B0C0D0E0F'`.
    SELECT COUNT( * ) FROM zr_acaptesttypes WHERE (float_where) INTO @DATA(floats).
    SELECT COUNT( * ) FROM zr_acaptesttypes WHERE (raw_where) INTO @DATA(raws).
    cl_abap_unit_assert=>assert_true( xsdbool( floats >= 0 AND raws >= 0 ) ).
  ENDMETHOD.


  METHOD qualified_conditions.
    cl_abap_unit_assert=>assert_equals(
      exp = `p~orderId = 'orderId' AND lower( p~itemNo ) LIKE c1~itemNo AND p~itemNo = @d1`
      act = zcl_acap_query=>qualify( entity = entity text = `orderId = 'orderId' AND lower( itemNo ) LIKE c1~itemNo AND itemNo = @d1` ) ).
  ENDMETHOD.


  METHOD key_texts.
    cl_abap_unit_assert=>assert_equals(
      exp = `(orderId='O''1',itemNo='0001')`
      act = zcl_acap_query=>key_text( entity = entity
                                     keys   = VALUE #( ( field = `orderid` literal = `O'1` is_string = abap_true )
                                                       ( field = `itemno` literal = `0001` is_string = abap_true ) ) ) ).
  ENDMETHOD.


  METHOD link_condition.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(parent) = service-entities[ name = `Orders` ].
    DATA row TYPE REF TO data.
    CREATE DATA row TYPE (`ZR_ACAPTESTORDER`).
    ASSIGN COMPONENT `ORDERID` OF STRUCTURE row->* TO FIELD-SYMBOL(<id>).
    <id> = `A'1`.
    cl_abap_unit_assert=>assert_equals(
      exp = `orderid = ` && '`A''1`'
      act = zcl_acap_query=>link_where( parent = parent composition = parent-compositions[ 1 ] row = row ) ).
  ENDMETHOD.


  METHOD link_blocks.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `composition Notes : Notes[] on orderId = orderId, itemNo = itemNo` )
        ( `entity Notes as projection on zr_acaptestnote` ) ( `key orderId, itemNo, noteNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA rows TYPE STANDARD TABLE OF zr_acaptestitem WITH EMPTY KEY.
    rows = VALUE #( ( orderId = `A` itemNo = '0001' ) ( orderId = `A` itemNo = '0002' )
                    ( orderId = `B` itemNo = '0001' ) ( orderId = `A` itemNo = '0001' ) ).
    " one link field: each value once, two to a block
    DATA(orders) = service-entities[ name = `Orders` ].
    DATA(one) = zcl_acap_query=>link_conditions( entity = orders composition = orders-compositions[ 1 ]
                                                rows = rows block = 1 ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid IN ( ``A`` )` ) ( `orderid IN ( ``B`` )` ) )
                                        act = one ).
    " two link fields: only the combinations that exist
    DATA(items) = service-entities[ name = `Items` ].
    DATA(two) = zcl_acap_query=>link_conditions( entity = items composition = items-compositions[ 1 ]
                                                rows = rows block = 2 ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE string_table(
              ( `( orderid = ``A`` AND itemno = ``0001`` ) OR ( orderid = ``A`` AND itemno = ``0002`` )` )
              ( `( orderid = ``B`` AND itemno = ``0001`` )` ) )
      act = two ).
  ENDMETHOD.


  METHOD combine_and_inject.
    cl_abap_unit_assert=>assert_equals( exp = `a = 1` act = zcl_acap_query=>combine( first = `a = 1` second = `` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `b = 2` act = zcl_acap_query=>combine( first = `` second = `b = 2` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `( a = 1 OR c = 3 ) AND ( b = 2 )`
                                        act = zcl_acap_query=>combine( first = `a = 1 OR c = 3` second = `b = 2` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `{"a":1,"Items":[]}`
                                        act = zcl_acap_fragments=>inject( json = `{"a":1}` fragment = `,"Items":[]` ) ).
  ENDMETHOD.


  METHOD guid_key.
    DATA(tags) = VALUE zif_acap_model=>ty_entity(
      name   = `Tags`
      keys   = VALUE #( ( `tagId` ) )
      fields = VALUE #( ( name = `tagId` prop = `tagId` edm = `Edm.Guid` is_key = abap_true ) ) ).
    " no quotes, quotes, any case: the same condition; the text of the key is small letters, no quotes
    DATA(expected) = |tagId = { cl_abap_dyn_prg=>quote_str( `1B2C3D4E000040008000123456789ABC` ) }|.
    DATA(plain) = VALUE zif_acap_url=>ty_keys( ( field = `tagId` literal = `1b2c3d4e-0000-4000-8000-123456789abc` ) ).
    DATA(quoted) = VALUE zif_acap_url=>ty_keys( ( field = `tagId` literal = `1B2C3D4E-0000-4000-8000-123456789ABC` is_string = abap_true ) ).
    cl_abap_unit_assert=>assert_equals( exp = expected act = zcl_acap_query=>where_key( entity = tags keys = plain ) ).
    cl_abap_unit_assert=>assert_equals( exp = expected act = zcl_acap_query=>where_key( entity = tags keys = quoted ) ).
    cl_abap_unit_assert=>assert_equals( exp = `(1b2c3d4e-0000-4000-8000-123456789abc)`
                                        act = zcl_acap_query=>key_text( entity = tags keys = quoted ) ).
    TRY.
        zcl_acap_query=>where_key( entity = tags keys = VALUE #( ( field = `tagId` literal = `abc` ) ) ).
        cl_abap_unit_assert=>fail( `a GUID of the wrong shape` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 400 act = error->status ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
