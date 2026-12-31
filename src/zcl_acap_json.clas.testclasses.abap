CLASS ltc_json DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS strings FOR TESTING.
    METHODS integers FOR TESTING.
    METHODS decimals FOR TESTING.
    METHODS dates FOR TESTING.
    METHODS timestamp FOR TESTING.
    METHODS guid_and_binary FOR TESTING.
    METHODS rows FOR TESTING.
    METHODS field
      IMPORTING edm           TYPE string
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_field.
ENDCLASS.


CLASS ltc_json IMPLEMENTATION.

  METHOD field.
    result = VALUE #( name = `f` prop = `f` edm = edm ).
  ENDMETHOD.


  METHOD strings.
    DATA text TYPE c LENGTH 10 VALUE 'abc'.
    cl_abap_unit_assert=>assert_equals( exp = `"abc"` act = zcl_acap_json=>literal( field = field( `Edm.String` ) raw = text ieee754 = abap_false ) ).
    DATA tricky TYPE string.
    tricky = |a"b\\c\n|.
    cl_abap_unit_assert=>assert_equals( exp = `"a\"b\\c\n"` act = zcl_acap_json=>literal( field = field( `Edm.String` ) raw = tricky ieee754 = abap_false ) ).
    DATA number TYPE n LENGTH 4 VALUE '0007'.
    cl_abap_unit_assert=>assert_equals( exp = `"0007"` act = zcl_acap_json=>literal( field = field( `Edm.String` ) raw = number ieee754 = abap_false ) ).
  ENDMETHOD.


  METHOD integers.
    DATA small TYPE i VALUE -42.
    cl_abap_unit_assert=>assert_equals( exp = `-42` act = zcl_acap_json=>literal( field = field( `Edm.Int32` ) raw = small ieee754 = abap_true ) ).
    DATA big TYPE int8 VALUE 9007199254740993.
    cl_abap_unit_assert=>assert_equals( exp = `9007199254740993` act = zcl_acap_json=>literal( field = field( `Edm.Int64` ) raw = big ieee754 = abap_false ) ).
    cl_abap_unit_assert=>assert_equals( exp = `"9007199254740993"` act = zcl_acap_json=>literal( field = field( `Edm.Int64` ) raw = big ieee754 = abap_true ) ).
  ENDMETHOD.


  METHOD decimals.
    DATA price TYPE p LENGTH 8 DECIMALS 2 VALUE '-1234.50'.
    cl_abap_unit_assert=>assert_equals( exp = `-1234.5` act = zcl_acap_json=>literal( field = field( `Edm.Decimal` ) raw = price ieee754 = abap_false ) ).
    cl_abap_unit_assert=>assert_equals( exp = `"-1234.5"` act = zcl_acap_json=>literal( field = field( `Edm.Decimal` ) raw = price ieee754 = abap_true ) ).
    DATA zero TYPE p LENGTH 8 DECIMALS 2.
    cl_abap_unit_assert=>assert_equals( exp = `0` act = zcl_acap_json=>literal( field = field( `Edm.Decimal` ) raw = zero ieee754 = abap_false ) ).
    DATA double TYPE f VALUE '1.5'.
    cl_abap_unit_assert=>assert_char_cp( act = zcl_acap_json=>literal( field = field( `Edm.Double` ) raw = double ieee754 = abap_true ) exp = `1.5*` ).
  ENDMETHOD.


  METHOD dates.
    DATA date TYPE d VALUE '20261231'.
    cl_abap_unit_assert=>assert_equals( exp = `"2026-12-31"` act = zcl_acap_json=>literal( field = field( `Edm.Date` ) raw = date ieee754 = abap_false ) ).
    DATA none TYPE d.
    cl_abap_unit_assert=>assert_equals( exp = `null` act = zcl_acap_json=>literal( field = field( `Edm.Date` ) raw = none ieee754 = abap_false ) ).
    DATA time TYPE t VALUE '235901'.
    cl_abap_unit_assert=>assert_equals( exp = `"23:59:01"` act = zcl_acap_json=>literal( field = field( `Edm.TimeOfDay` ) raw = time ieee754 = abap_false ) ).
  ENDMETHOD.


  METHOD timestamp.
    DATA stamp TYPE utclong VALUE '2026-12-18 01:02:03.1234567'.
    cl_abap_unit_assert=>assert_equals( exp = `"2026-12-18T01:02:03.1234567Z"`
                                        act = zcl_acap_json=>literal( field = field( `Edm.DateTimeOffset` ) raw = stamp ieee754 = abap_false ) ).
    DATA none TYPE utclong.
    cl_abap_unit_assert=>assert_equals( exp = `null` act = zcl_acap_json=>literal( field = field( `Edm.DateTimeOffset` ) raw = none ieee754 = abap_false ) ).
  ENDMETHOD.


  METHOD guid_and_binary.
    DATA guid TYPE x LENGTH 16 VALUE '00112233445566778899AABBCCDDEEFF'.
    cl_abap_unit_assert=>assert_equals( exp = `"00112233-4455-6677-8899-aabbccddeeff"`
                                        act = zcl_acap_json=>literal( field = field( `Edm.Guid` ) raw = guid ieee754 = abap_false ) ).
    DATA bin TYPE xstring VALUE '414243'.
    cl_abap_unit_assert=>assert_equals( exp = `"QUJD"` act = zcl_acap_json=>literal( field = field( `Edm.Binary` ) raw = bin ieee754 = abap_false ) ).
  ENDMETHOD.


  METHOD rows.
    TYPES: BEGIN OF ty_row,
             orderId TYPE c LENGTH 10,
             total    TYPE p LENGTH 8 DECIMALS 2,
             note     TYPE string,
           END OF ty_row.
    DATA(data) = VALUE ty_row( orderId = 'A1' total = '2.50' note = `x` ).
    DATA(fields) = VALUE zif_acap_model=>ty_fields( ( name = `orderId` prop = `orderId` edm = `Edm.String` )
                                                    ( name = `total` prop = `total` edm = `Edm.Decimal` )
                                                    ( name = `note` prop = `remark` edm = `Edm.String` )
                                                    ( name = `missing` prop = `missing` edm = `Edm.String` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `{"orderId":"A1","total":2.5,"remark":"x"}`
                                        act = zcl_acap_json=>row( fields = fields names = VALUE #( ) data = data ieee754 = abap_false ) ).
    cl_abap_unit_assert=>assert_equals( exp = `{"total":"2.5"}`
                                        act = zcl_acap_json=>row( fields = fields names = VALUE #( ( `total` ) ) data = data ieee754 = abap_true ) ).
  ENDMETHOD.

ENDCLASS.
