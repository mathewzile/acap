"! Fields of table entities held in memory, for unit tests of services
CLASS zcl_acap_meta_fake DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES zif_acap_meta_reader.

    "! Registers the fields of a table entity
    METHODS add
      IMPORTING source        TYPE string
                fields        TYPE zif_acap_meta_reader=>ty_meta_fields
      RETURNING VALUE(result) TYPE REF TO zcl_acap_meta_fake.

    "! A reader that knows the unit test table entities ZR_ACAPTest*
    CLASS-METHODS test_tables
      RETURNING VALUE(result) TYPE REF TO zcl_acap_meta_fake.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_entry,
        source TYPE string,
        fields TYPE zif_acap_meta_reader=>ty_meta_fields,
      END OF ty_entry.
    DATA entries TYPE HASHED TABLE OF ty_entry WITH UNIQUE KEY source.
ENDCLASS.



CLASS zcl_acap_meta_fake IMPLEMENTATION.

  METHOD add.
    " field names in lower case, as the runtime type of a table gives them
    INSERT VALUE #( source = to_lower( source )
                    fields = VALUE #( FOR field IN fields
                                      ( VALUE #( BASE field name = to_lower( field-name ) ) ) ) ) INTO TABLE entries.
    result = me.
  ENDMETHOD.


  METHOD test_tables.
    result = NEW #( ).
    result->add( source = `zr_acaptestorder`
                 fields = VALUE #(
                   ( name = `orderId`   type_kind = cl_abap_typedescr=>typekind_char    length = 10 )
                   ( name = `customer`   type_kind = cl_abap_typedescr=>typekind_char    length = 40 )
                   ( name = `total`      type_kind = cl_abap_typedescr=>typekind_packed  length = 8 decimals = 2 )
                   ( name = `createdAt` type_kind = cl_abap_typedescr=>typekind_utclong length = 8 )
                   ( name = `changedAt` type_kind = cl_abap_typedescr=>typekind_utclong length = 8 )
                   ( name = `createdBy` type_kind = cl_abap_typedescr=>typekind_char    length = 12 )
                   ( name = `changedBy` type_kind = cl_abap_typedescr=>typekind_char    length = 12 ) ) ).
    result->add( source = `zr_acaptestitem`
                 fields = VALUE #(
                   ( name = `orderId` type_kind = cl_abap_typedescr=>typekind_char   length = 10 )
                   ( name = `itemNo`  type_kind = cl_abap_typedescr=>typekind_num    length = 4 )
                   ( name = `product`  type_kind = cl_abap_typedescr=>typekind_char   length = 40 )
                   ( name = `quantity` type_kind = cl_abap_typedescr=>typekind_int    length = 4 )
                   ( name = `price`    type_kind = cl_abap_typedescr=>typekind_packed length = 6 decimals = 2 ) ) ).
    result->add( source = `zr_acaptestnote`
                 fields = VALUE #(
                   ( name = `orderId`  type_kind = cl_abap_typedescr=>typekind_char length = 10 )
                   ( name = `itemNo`   type_kind = cl_abap_typedescr=>typekind_num  length = 4 )
                   ( name = `noteNo`   type_kind = cl_abap_typedescr=>typekind_num  length = 2 )
                   ( name = `noteText` type_kind = cl_abap_typedescr=>typekind_char length = 60 ) ) ).
    result->add( source = `zr_acaptestdetail`
                 fields = VALUE #(
                   ( name = `orderId` type_kind = cl_abap_typedescr=>typekind_char length = 10 )
                   ( name = `carrier` type_kind = cl_abap_typedescr=>typekind_char length = 40 )
                   ( name = `weight`  type_kind = cl_abap_typedescr=>typekind_int  length = 4 )
                   ( name = `shipOn`  type_kind = cl_abap_typedescr=>typekind_date length = 8 ) ) ).
    result->add( source = `zr_acaptestcode`
                 fields = VALUE #(
                   ( name = `codeId` type_kind = cl_abap_typedescr=>typekind_char length = 40 )
                   ( name = `text`   type_kind = cl_abap_typedescr=>typekind_char length = 40 ) ) ).
    result->add( source = `zr_acaptestcodetext`
                 fields = VALUE #(
                   ( name = `codeId` type_kind = cl_abap_typedescr=>typekind_char length = 40 )
                   ( name = `locale` type_kind = cl_abap_typedescr=>typekind_char length = 5 )
                   ( name = `text`   type_kind = cl_abap_typedescr=>typekind_char length = 40 ) ) ).
  ENDMETHOD.


  METHOD zif_acap_meta_reader~read.
    TRY.
        result = entries[ source = to_lower( source ) ]-fields.
      CATCH cx_sy_itab_line_not_found.
        RAISE EXCEPTION NEW zcx_acap_declaration( message = |{ source } does not exist| ).
    ENDTRY.
  ENDMETHOD.


  METHOD zif_acap_meta_reader~has_association.
    " only the fields are held in memory
    result = abap_true.
  ENDMETHOD.

ENDCLASS.
