CLASS zcl_acap_meta_rtti DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES zif_acap_meta_reader .
ENDCLASS.



CLASS zcl_acap_meta_rtti IMPLEMENTATION.

  METHOD zif_acap_meta_reader~read.
    DATA(flag_types) = VALUE string_table( ( `ABAP_BOOLEAN` ) ( `ABAP_BOOL` ) ( `BOOLEAN` ) ( `BOOLE_D` ) ( `XFELD` ) ).
    DATA descr TYPE REF TO cl_abap_typedescr.
    cl_abap_typedescr=>describe_by_name( EXPORTING  p_name         = to_upper( source )
                                         RECEIVING  p_descr_ref    = descr
                                         EXCEPTIONS type_not_found = 1
                                                    OTHERS         = 2 ).
    IF sy-subrc <> 0 OR descr IS NOT BOUND.
      RAISE EXCEPTION NEW zcx_acap_declaration( message = |{ source } does not exist| ).
    ENDIF.
    IF descr->kind <> cl_abap_typedescr=>kind_struct.
      RAISE EXCEPTION NEW zcx_acap_declaration( message = |{ source } is not a table entity| ).
    ENDIF.
    LOOP AT CAST cl_abap_structdescr( descr )->get_components( ) INTO DATA(component).
      IF component-type->kind <> cl_abap_typedescr=>kind_elem.
        RAISE EXCEPTION NEW zcx_acap_declaration(
          message = |{ source }: field { to_lower( component-name ) } is not a plain field| ).
      ENDIF.
      DATA(length) = component-type->length.
      " the Unicode length of C and N is in bytes
      IF component-type->type_kind = cl_abap_typedescr=>typekind_char
          OR component-type->type_kind = cl_abap_typedescr=>typekind_num.
        length = length / 2.
      ENDIF.
      " a STRING or XSTRING has no length: what RTTI reports (8) is the size of the reference
      IF component-type->type_kind = cl_abap_typedescr=>typekind_string
          OR component-type->type_kind = cl_abap_typedescr=>typekind_xstring.
        length = 0.
      ENDIF.
      " a flag: a character of length 1 whose data element says so (abap_boolean and its relatives)
      DATA(is_flag) = xsdbool( component-type->type_kind = cl_abap_typedescr=>typekind_char AND length = 1
                               AND line_exists( flag_types[ table_line = component-type->get_relative_name( ) ] ) ).
      INSERT VALUE #( name      = to_lower( component-name )
                      type_kind = component-type->type_kind
                      length    = length
                      decimals  = component-type->decimals
                      is_boolean = is_flag ) INTO TABLE result.
    ENDLOOP.
  ENDMETHOD.


  METHOD zif_acap_meta_reader~has_association.
    " the runtime type of a table entity does not list its associations: a path through one tells
    DATA count TYPE i.
    DATA(where) = |\\{ name }-{ target_field } IS NULL AND 1 = 0|.
    TRY.
        SELECT COUNT( * ) FROM (source) WHERE (where) INTO @count.
        result = abap_true.
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_error.
        result = abap_false.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
