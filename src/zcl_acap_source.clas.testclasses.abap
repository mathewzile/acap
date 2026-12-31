CLASS ltc_source DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    TYPES: BEGIN OF ty_row,
             orderid        TYPE c LENGTH 10,
             isactiveentity TYPE c LENGTH 1,
             hasdraftentity TYPE c LENGTH 1,
             shipon         TYPE d,
           END OF ty_row,
           ty_rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.
    DATA rows TYPE ty_rows.
    METHODS active_rows_and_own_drafts FOR TESTING RAISING cx_static_check.
    METHODS teardown.
ENDCLASS.


CLASS ltc_source IMPLEMENTATION.

  METHOD active_rows_and_own_drafts.
    DATA(model) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `@odata.draft.enabled` ) ( `@odata.draft.table: zacap_tst_ord_d` )
        ( `entity Orders as projection on zr_acaptestorder { *, Detail.shipOn }` ) ( `key orderId` )
        ( `composition Detail : Details on orderId = orderId` )
        ( `@odata.draft.table: zacap_tst_detl_d` )
        ( `entity Details as projection on zr_acaptestdetail` ) ( `key orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` ) ) )
      reader      = NEW zcl_acap_meta_rtti( ) ).
    DATA(user) = cl_abap_context_info=>get_user_technical_name( ).
    INSERT zr_acaptestorder FROM TABLE @( VALUE #( ( orderid = 'UT_D1' total = 1 ) ( orderid = 'UT_D2' total = 2 ) ) ).
    INSERT zr_acaptestdetail FROM TABLE @( VALUE #( ( orderid = 'UT_D1' shipon = '20260101' ) ) ).
    INSERT zacap_draft_adm FROM TABLE @( VALUE #( ( draftuuid = '01' root_table = 'ZACAP_TST_ORD_D' created_by = user )
                                                  ( draftuuid = '02' root_table = 'ZACAP_TST_ORD_D' created_by = 'OTHER' ) ) ).
    zcl_acap_source=>forget_drafts( ).
    INSERT zacap_tst_ord_d FROM TABLE @( VALUE #(
      ( orderid = 'UT_D1' total = 11 draftuuid = '01' hasactiveentity = 'X' )
      ( orderid = 'UT_D2' total = 12 draftuuid = '02' hasactiveentity = 'X' )
      ( orderid = 'UT_D3' total = 13 draftuuid = '01' ) ) ).
    INSERT zacap_tst_detl_d FROM TABLE @( VALUE #( ( orderid = 'UT_D1' shipon = '20270101' draftuuid = '01' ) ) ).

    " an entity without drafts is read from its table
    cl_abap_unit_assert=>assert_false( zcl_acap_source=>needs_with( zcl_acap_source=>from( model-entities[ name = `Items` ] ) ) ).

    " active rows and the drafts of this user; the draft of the other user only shows in the flag
    DATA(source) = zcl_acap_source=>from( model-entities[ name = `Orders` ] ).
    DATA(text) = zcl_acap_source=>with( |SELECT orderid, isactiveentity, hasdraftentity, shipon FROM { source } |
                                     && |WHERE orderid LIKE 'UT_D%' ORDER BY orderid, isactiveentity DESCENDING| ).
    WITH (text) INTO CORRESPONDING FIELDS OF TABLE @rows.
    cl_abap_unit_assert=>assert_equals( act = rows
                                        exp = VALUE ty_rows( ( orderid = 'UT_D1' isactiveentity = 'X' hasdraftentity = 'X' shipon = '20260101' )
                                                             ( orderid = 'UT_D1' shipon = '20270101' )
                                                             ( orderid = 'UT_D2' isactiveentity = 'X' hasdraftentity = 'X' )
                                                             ( orderid = 'UT_D3' ) ) ).
  ENDMETHOD.


  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

ENDCLASS.
