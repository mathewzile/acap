CLASS ltc_search DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS search_clause FOR TESTING RAISING cx_static_check.
    METHODS search_errors FOR TESTING RAISING cx_static_check.
    METHODS searchable_orders
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_entity
      RAISING   cx_static_check.
    METHODS term
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.


CLASS ltc_search IMPLEMENTATION.

  METHOD searchable_orders.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` ) ( `@cds.search: { customer }` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    result = service-entities[ 1 ].
  ENDMETHOD.


  METHOD term.
    result = |( upper( customer ) LIKE `%{ text }%` ESCAPE '#' )|.
  ENDMETHOD.


  METHOD search_clause.
    DATA(orders) = searchable_orders( ).
    DATA(one) = zcl_acap_search=>search_where( entity = orders search = `ab` ).
    cl_abap_unit_assert=>assert_equals( exp = term( `AB` ) act = one ).
    " words are ANDed, OR starts an alternative, a phrase stays one word
    DATA(two) = zcl_acap_search=>search_where( entity = orders search = `a b OR "c d"` ).
    cl_abap_unit_assert=>assert_equals( exp = |( ( { term( `A` ) } AND { term( `B` ) } ) OR { term( `C D` ) } )| act = two ).
    " NOT and a leading minus exclude a word
    DATA(not_a) = zcl_acap_search=>search_where( entity = orders search = `a NOT b` ).
    DATA(minus_a) = zcl_acap_search=>search_where( entity = orders search = `a -b` ).
    cl_abap_unit_assert=>assert_equals( exp = |( { term( `A` ) } AND NOT ( { term( `B` ) } ) )| act = not_a ).
    cl_abap_unit_assert=>assert_equals( exp = not_a act = minus_a ).
    cl_abap_unit_assert=>assert_equals( exp = |NOT ( { term( `A B` ) } )|
                                        act = zcl_acap_search=>search_where( entity = orders search = `NOT "a b"` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |NOT ( NOT ( { term( `A` ) } ) )|
                                        act = zcl_acap_search=>search_where( entity = orders search = `NOT NOT a` ) ).
    " parentheses: AND binds tighter than OR, NOT tighter than AND; a parenthesis may touch its words
    cl_abap_unit_assert=>assert_equals( exp = |( { term( `A` ) } OR ( { term( `B` ) } AND { term( `C` ) } ) )|
                                        act = zcl_acap_search=>search_where( entity = orders search = `a OR b AND c` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |( ( { term( `A` ) } OR { term( `B` ) } ) AND { term( `C` ) } )|
                                        act = zcl_acap_search=>search_where( entity = orders search = `(a OR b) c` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |( { term( `X` ) } AND NOT ( ( { term( `A` ) } OR { term( `B` ) } ) ) )|
                                        act = zcl_acap_search=>search_where( entity = orders search = `x AND NOT(a OR b)` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |( ( { term( `A` ) } AND ( { term( `B` ) } OR { term( `C` ) } ) ) OR { term( `D` ) } )|
                                        act = zcl_acap_search=>search_where( entity = orders search = `(a (b OR c)) OR d` ) ).
    " a parenthesis inside a phrase is text
    cl_abap_unit_assert=>assert_equals( exp = term( `A (B)` )
                                        act = zcl_acap_search=>search_where( entity = orders search = `"a (b)"` ) ).
    " * is any characters, in a phrase it is itself
    cl_abap_unit_assert=>assert_equals( exp = term( `A%B` )
                                        act = zcl_acap_search=>search_where( entity = orders search = `a*b` ) ).
    cl_abap_unit_assert=>assert_equals( exp = term( `A*B` )
                                        act = zcl_acap_search=>search_where( entity = orders search = `"a*b"` ) ).
    " without @cds.search every text, less what is left out
    LOOP AT orders-fields ASSIGNING FIELD-SYMBOL(<field>).
      <field>-searchable = abap_false.
    ENDLOOP.
    orders-not_searched = VALUE #( ( `customer` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ( `createdby` ) ( `changedby` ) )
                                        act = zcl_acap_search=>fields_of( orders ) ).
    orders-search_off = abap_true.
    cl_abap_unit_assert=>assert_initial( zcl_acap_search=>fields_of( orders ) ).
    orders = searchable_orders( ).
    " LIKE wildcards and quotes in the text are literal
    DATA(wild) = zcl_acap_search=>search_where( entity = orders search = `5%_#` ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = wild sub = '`%5#%#_##%`' ) >= 0 ) ).
  ENDMETHOD.


  METHOD search_errors.
    DATA(orders) = searchable_orders( ).
    DATA(plain) = VALUE zif_acap_model=>ty_entity( name = `X` ).
    TYPES: BEGIN OF ty_case,
             entity TYPE zif_acap_model=>ty_entity,
             text   TYPE string,
             status TYPE i,
           END OF ty_case.
    TYPES ty_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    DATA(cases) = VALUE ty_cases(
      ( entity = orders text = `a NOT`   status = 400 )
      ( entity = orders text = `(a OR b` status = 400 )
      ( entity = orders text = `a OR b)` status = 400 )
      ( entity = orders text = `()` status = 400 )
      ( entity = orders text = `a OR` status = 400 )
      ( entity = orders text = `a AND OR b` status = 400 )
      ( entity = orders text = `-` status = 400 )
      ( entity = orders text = repeat( val = `(` occ = 12 ) && `a` && repeat( val = `)` occ = 12 ) status = 400 )
      ( entity = orders text = `"open`   status = 400 )
      ( entity = orders text = `OR`      status = 400 )
      ( entity = plain  text = `a`       status = 400 ) ).
    LOOP AT cases INTO DATA(case).
      TRY.
          zcl_acap_search=>search_where( entity = case-entity search = case-text ).
          cl_abap_unit_assert=>fail( |{ case-text } should fail| ).
        CATCH zcx_axp_http_error INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = case-status act = error->status msg = case-text ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
