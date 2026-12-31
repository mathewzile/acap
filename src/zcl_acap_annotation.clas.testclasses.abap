CLASS ltc_annotation DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS statements FOR TESTING RAISING cx_static_check.
    METHODS every_value FOR TESTING RAISING cx_static_check.
    METHODS same_in_three_forms FOR TESTING RAISING cx_static_check.
    METHODS syntax_errors FOR TESTING.
    METHODS groups FOR TESTING RAISING cx_static_check.
    "! The values of the first annotation as path = kind text
    METHODS values
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_acap_declaration.
ENDCLASS.


CLASS ltc_annotation IMPLEMENTATION.

  METHOD values.
    DATA(reader) = NEW zcl_acap_annotation( VALUE #( ( text ) ) ).
    DATA(statements) = reader->statements( ).
    DATA(statement) = VALUE #( statements[ 1 ] OPTIONAL ).
    DATA read TYPE zcl_acap_annotation=>ty_values.
    DATA(at) = 1.
    reader->read( EXPORTING tokens = statement CHANGING at = at values = read ).
    cl_abap_unit_assert=>assert_equals( exp = lines( statement ) + 1 act = at msg = text ).
    result = VALUE #( FOR value IN read ( |{ value-path } { value-kind } { value-text }| ) ).
  ENDMETHOD.


  METHOD statements.
    DATA(all) = NEW zcl_acap_annotation( VALUE #(
      ( `a b // the end; of it` ) ( `` ) ( `c;d ;` ) ( `e { x;` ) ( `// inside` ) ( `y }` ) ( `f 'it''s // ; {' g` ) ) )->statements( ).
    DATA(texts) = VALUE string_table( FOR one IN all
      ( concat_lines_of( table = VALUE string_table( FOR token IN one ( token-text ) ) sep = `|` ) ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = VALUE string_table( ( `a|b` ) ( `c` ) ( `d` ) ( `e|{|x|;|y|}` ) ( `f|'it''s // ; {'|g` ) )
      act = texts ).
    cl_abap_unit_assert=>assert_equals( exp = 6 act = all[ 4 ][ 5 ]-line ).
  ENDMETHOD.


  METHOD every_value.
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a.b boolean true` ) ) act = values( `@a.b` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a boolean false` ) ) act = values( `@a: false` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a text it's : , = //` ) ) act = values( `@a:'it''s : , = //'` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a number -1.5` ) ) act = values( `@a: -1.5` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a symbol Mandatory` ) ) act = values( `@a: #Mandatory` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a reference $user.x` ) ) act = values( `@a: $user.x` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a nothing ` ) ) act = values( `@a: [ ]` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a nothing ` ) ) act = values( `@a: {}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a expression (x = ')') and  y` ) )
                                        act = values( `@a: ( (x = ')') and  y )` ) ).
    " a comma behind the last one is allowed, as in CAP
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a[1] number 1` ) ( `a[2].b text c` ) ( `a[2].d boolean true` ) )
                                        act = values( `@a: [1, { b: 'c', d }, ]` ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `a.b#q number 1` ) ) act = values( `@a.b #q: 1` ) ).
  ENDMETHOD.


  METHOD same_in_three_forms.
    DATA(expected) = VALUE string_table( ( `a.b number 1` ) ( `a.c boolean true` ) ).
    cl_abap_unit_assert=>assert_equals( exp = expected act = values( `@(a.b: 1, a.c)` ) ).
    cl_abap_unit_assert=>assert_equals( exp = expected act = values( `@a: { b: 1, c }` ) ).
    cl_abap_unit_assert=>assert_equals( exp = expected act = values( `@(a: { b: 1, c: true })` ) ).
  ENDMETHOD.


  METHOD syntax_errors.
    LOOP AT VALUE string_table( ( `@a: 'open` ) ( `@a: [1` ) ( `@a: 1]` ) ( `@a:` ) ( `@a: [1 2]` ) ( `@a: { b: 1 c }` )
                                ( `@ a` ) ( `@a: { 'b': 1 }` ) ( `@a: =` ) ( `// @a` ) ( `x // @a` ) ) INTO DATA(text).
      TRY.
          values( text ).
          cl_abap_unit_assert=>fail( |{ text }: an error was expected| ).
        CATCH zcx_acap_declaration INTO DATA(error).
          cl_abap_unit_assert=>assert_equals( exp = 1 act = error->line msg = text ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.


  METHOD groups.
    DATA(all) = zcl_acap_annotation=>group( VALUE #(
      ( path = `common.sideEffects#Q1.TargetProperties[1]` kind = zcl_acap_annotation=>kind-text text = `x` line = 3 )
      ( path = `Common.ValueListWithFixedValues` kind = zcl_acap_annotation=>kind-boolean text = `true` )
      ( path = `Common.SideEffects#Q1.TargetProperties[2]` kind = zcl_acap_annotation=>kind-text text = `y` )
      ( path = `Common.SideEffects.TargetProperties[1]` kind = zcl_acap_annotation=>kind-text text = `z` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( all ) ).
    cl_abap_unit_assert=>assert_equals( exp = `@Common.SideEffects` act = all[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `Q1` act = all[ 1 ]-qualifier ).
    cl_abap_unit_assert=>assert_equals( exp = `.TargetProperties[2]` act = all[ 1 ]-values[ 2 ]-path ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = all[ 1 ]-line ).
    cl_abap_unit_assert=>assert_true( zcl_acap_annotation=>flag( all[ 2 ] ) ).
    LOOP AT VALUE string_table( ( `readonlyy` ) ( `required` ) ( `Common` ) ) INTO DATA(name).
      TRY.
          zcl_acap_annotation=>group( VALUE #( ( path = name kind = zcl_acap_annotation=>kind-boolean text = `true` ) ) ).
          cl_abap_unit_assert=>fail( name ).
        CATCH zcx_acap_declaration ##NO_HANDLER.
      ENDTRY.
    ENDLOOP.
    TRY.
        zcl_acap_annotation=>flag( VALUE #( name = `@readonly` values = VALUE #( ( kind = zcl_acap_annotation=>kind-text ) ) ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_acap_declaration ##NO_HANDLER.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
