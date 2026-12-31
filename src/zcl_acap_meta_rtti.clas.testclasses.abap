" services over the test tables, read with the real reader
CLASS lcl_orders DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_orders IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #( ( `service Orders` )
                      ( `entity Orders as projection on zr_acaptestorder` ) ( `  key orderId` )
                      ( `entity Items as projection on zr_acaptestitem` ) ( `  key orderId, itemNo` ) ).
  ENDMETHOD.
ENDCLASS.

CLASS lcl_types DEFINITION FINAL INHERITING FROM zcl_acap_service.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_types IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #( ( `service Types` ) ( `entity Types as projection on zr_acaptesttypes` ) ( `  key id` ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_rtti DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS reads_a_table_entity FOR TESTING RAISING cx_static_check.
    METHODS unknown_name FOR TESTING.
    METHODS not_a_structure FOR TESTING.
    METHODS orders_on_real_entities FOR TESTING RAISING cx_static_check.
    METHODS every_type FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltc_rtti IMPLEMENTATION.

  METHOD reads_a_table_entity.
    DATA(fields) = NEW zcl_acap_meta_rtti( )->zif_acap_meta_reader~read( `ZR_ACAPTESTORDER` ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `orderid` ) ( `customer` ) ( `total` ) ( `createdat` ) ( `changedat` )
                                                            ( `createdby` ) ( `changedby` ) )
                                        act = VALUE string_table( FOR f IN fields ( f-name ) ) ).
    " the Unicode length of C is in bytes: the reader reports characters
    cl_abap_unit_assert=>assert_equals( exp = 10 act = fields[ name = `orderid` ]-length ).
    cl_abap_unit_assert=>assert_equals( exp = 40 act = fields[ name = `customer` ]-length ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_packed act = fields[ name = `total` ]-type_kind ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = fields[ name = `total` ]-decimals ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_utclong act = fields[ name = `createdat` ]-type_kind ).
    DATA(items) = NEW zcl_acap_meta_rtti( )->zif_acap_meta_reader~read( `zr_acaptestitem` ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_num act = items[ name = `itemno` ]-type_kind ).
    cl_abap_unit_assert=>assert_equals( exp = 4 act = items[ name = `itemno` ]-length ).
  ENDMETHOD.


  METHOD unknown_name.
    TRY.
        NEW zcl_acap_meta_rtti( )->zif_acap_meta_reader~read( `ZACAP_NO_SUCH_THING` ).
        cl_abap_unit_assert=>fail( `An error was expected` ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = `ZACAP_NO_SUCH_THING does not exist` act = error->get_text( ) ).
    ENDTRY.
  ENDMETHOD.


  METHOD not_a_structure.
    TRY.
        NEW zcl_acap_meta_rtti( )->zif_acap_meta_reader~read( `STRING` ).
        cl_abap_unit_assert=>fail( `An error was expected` ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->get_text( ) exp = `*is not a table entity` ).
    ENDTRY.
  ENDMETHOD.


  METHOD every_type.
    " one field of each type, read from the real table entity
    DATA(model) = NEW lcl_types( )->get_model( ).
    DATA(entity) = model-entities[ 1 ].
    DATA(edm) = VALUE string_table( FOR f IN entity-fields ( |{ f-name }={ f-edm }| ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE string_table( ( `id=Edm.String` ) ( `name=Edm.String` ) ( `born=Edm.Date` ) ( `alarm=Edm.TimeOfDay` )
                                ( `counti=Edm.Int32` ) ( `big=Edm.Int64` ) ( `amount=Edm.Decimal` ) ( `ratio=Edm.Double` )
                                ( `stamp=Edm.DateTimeOffset` ) ( `uuid=Edm.Guid` ) )
      act = edm ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = entity-fields[ name = `amount` ]-decimals ).
    cl_abap_unit_assert=>assert_equals( exp = 11 act = entity-fields[ name = `amount` ]-length ).
  ENDMETHOD.


  METHOD orders_on_real_entities.
    " the whole path with the real reader: parser, RTTI, model, metadata
    DATA(metadata) = zcl_acap_csdl=>metadata( NEW lcl_orders( )->get_model( ) ).
    cl_abap_unit_assert=>assert_char_cp( act = metadata exp = `*<Property Name="orderId" Type="Edm.String" Nullable="false" MaxLength="10"/>*` ).
    cl_abap_unit_assert=>assert_char_cp( act = metadata exp = `*<Property Name="total" Type="Edm.Decimal" Precision="15" Scale="2"/>*` ).
    cl_abap_unit_assert=>assert_char_cp( act = metadata exp = `*<Property Name="price" Type="Edm.Decimal" Precision="11" Scale="2"/>*` ).
  ENDMETHOD.

ENDCLASS.
