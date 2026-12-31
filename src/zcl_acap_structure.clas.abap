CLASS zcl_acap_structure DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! Checks a JSON value against the type of a parameter, and puts it into ABAP data when target is given: a
    "! structure, a standard table or a single field. Components are found by name, whatever the capitals and
    "! underscores (productName, PRODUCTNAME, PRODUCT_NAME); a field without a component is left out.
    "! path: how messages name the value
    CLASS-METHODS take
      IMPORTING param   TYPE zif_acap_model=>ty_param
                node    TYPE REF TO zif_axp_json_node
                service TYPE zif_acap_model=>ty_service
                path    TYPE string
                target  TYPE REF TO data OPTIONAL
      RAISING   zcx_axp_http_error.

    "! ABAP data as JSON of the type; a field without a component is null
    CLASS-METHODS json
      IMPORTING param         TYPE zif_acap_model=>ty_param
                data          TYPE any
                service       TYPE zif_acap_model=>ty_service
                ieee754       TYPE abap_bool
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

  PROTECTED SECTION.
  PRIVATE SECTION.
    "! The fields of a declared type, or the properties of an entity
    CLASS-METHODS fields_of
      IMPORTING structure     TYPE string
                service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_params.
    CLASS-METHODS component_of
      IMPORTING name          TYPE string
                structure     TYPE REF TO data
      RETURNING VALUE(result) TYPE REF TO data.
    "! A variable that holds every value of the type
    CLASS-METHODS variable
      IMPORTING edm           TYPE string
      RETURNING VALUE(result) TYPE REF TO data.
    CLASS-METHODS invalid
      IMPORTING message       TYPE string
                path          TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_structure IMPLEMENTATION.

  METHOD invalid.
    result = zcx_axp_http_error=>bad_request( message = message target = path ).
  ENDMETHOD.


  METHOD take.
    IF param-many = abap_true.
      IF node->get_kind( ) <> zif_axp_json_node=>kind-array.
        RAISE EXCEPTION invalid( message = |{ path } must be an array| path = path ).
      ENDIF.
      FIELD-SYMBOLS <table> TYPE STANDARD TABLE.
      IF target IS BOUND.
        ASSIGN target->* TO <table>.
      ENDIF.
      DATA(one) = param.
      one-many = abap_false.
      DATA line TYPE REF TO data.
      DO node->size( ) TIMES.
        DATA(index) = sy-index.
        IF target IS BOUND.
          APPEND INITIAL LINE TO <table> REFERENCE INTO line.
        ENDIF.
        take( param = one node = node->at( index ) service = service path = |{ path }/{ index - 1 }| target = line ).
      ENDDO.
      RETURN.
    ENDIF.

    IF node->get_kind( ) = zif_axp_json_node=>kind-null.
      RETURN.
    ENDIF.

    IF param-structure IS INITIAL.
      DATA(value) = variable( param-edm ).
      TRY.
          zcl_acap_body=>convert( EXPORTING field  = VALUE #( prop = path edm = param-edm length = param-length decimals = param-decimals )
                                            node   = node
                                  CHANGING  target = value->* ).
        CATCH zcx_axp_http_error INTO DATA(error).
          RAISE EXCEPTION invalid( message = error->message path = path ).
      ENDTRY.
      IF target IS BOUND.
        TRY.
            target->* = EXACT #( value->* ).
          CATCH cx_sy_conversion_error cx_sy_arithmetic_error.
            RAISE EXCEPTION zcx_axp_http_error=>internal( message = |{ path } does not fit into the field the handler has for it| ).
        ENDTRY.
      ENDIF.
      RETURN.
    ENDIF.

    IF node->get_kind( ) <> zif_axp_json_node=>kind-object.
      RAISE EXCEPTION invalid( message = |{ path } must be an object| path = path ).
    ENDIF.
    DATA(fields) = fields_of( structure = param-structure service = service ).
    LOOP AT node->names( ) INTO DATA(name).
      IF name CP `@*`.
        CONTINUE.
      ENDIF.
      READ TABLE fields INTO DATA(field) WITH KEY name = name.
      IF sy-subrc <> 0.
        RAISE EXCEPTION invalid( message = |{ param-structure } has no property { name }| path = |{ path }/{ name }| ).
      ENDIF.
      take( param   = field
            node    = node->get( name )
            service = service
            path    = |{ path }/{ name }|
            target  = COND #( WHEN target IS BOUND THEN component_of( name = name structure = target ) ) ).
    ENDLOOP.
  ENDMETHOD.


  METHOD json.
    IF param-many = abap_true.
      FIELD-SYMBOLS <table> TYPE ANY TABLE.
      ASSIGN data TO <table>.
      DATA(one) = param.
      one-many = abap_false.
      DATA items TYPE string_table.
      LOOP AT <table> ASSIGNING FIELD-SYMBOL(<line>).
        APPEND json( param = one data = <line> service = service ieee754 = ieee754 ) TO items.
      ENDLOOP.
      result = |[{ concat_lines_of( table = items sep = `,` ) }]|.
      RETURN.
    ENDIF.
    IF param-structure IS INITIAL.
      result = zcl_acap_json=>literal( field = VALUE #( edm = param-edm length = param-length decimals = param-decimals )
                                       raw = data ieee754 = ieee754 ).
      RETURN.
    ENDIF.
    DATA(row) = REF #( data ).
    LOOP AT fields_of( structure = param-structure service = service ) INTO DATA(field).
      DATA(component) = component_of( name = field-name structure = row ).
      APPEND |"{ field-name }":| && COND string( WHEN component IS BOUND
                                                 THEN json( param = field data = component->* service = service ieee754 = ieee754 )
                                                 ELSE `null` ) TO items.
    ENDLOOP.
    result = |\{{ concat_lines_of( table = items sep = `,` ) }\}|.
  ENDMETHOD.


  METHOD fields_of.
    READ TABLE service-types INTO DATA(type) WITH KEY name = structure.
    IF sy-subrc = 0.
      result = type-fields.
      RETURN.
    ENDIF.
    LOOP AT service-entities[ name = structure ]-fields INTO DATA(field) WHERE of_draft = abap_false AND of_tree = abap_false.
      APPEND VALUE #( name = field-prop edm = field-edm length = field-length decimals = field-decimals ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD component_of.
    ASSIGN structure->* TO FIELD-SYMBOL(<structure>).
    DATA(wanted) = to_upper( name ).
    ASSIGN COMPONENT wanted OF STRUCTURE <structure> TO FIELD-SYMBOL(<component>).
    IF sy-subrc = 0.
      result = REF #( <component> ).
      RETURN.
    ENDIF.
    wanted = replace( val = wanted sub = `_` with = `` occ = 0 ).
    DATA(description) = cl_abap_typedescr=>describe_by_data( <structure> ).
    IF description->kind <> cl_abap_typedescr=>kind_struct.
      RETURN.
    ENDIF.
    LOOP AT CAST cl_abap_structdescr( description )->get_included_view( ) INTO DATA(component).
      IF replace( val = component-name sub = `_` with = `` occ = 0 ) = wanted.
        ASSIGN COMPONENT component-name OF STRUCTURE <structure> TO <component>.
        result = REF #( <component> ).
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD variable.
    CASE edm.
      WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
        CREATE DATA result TYPE int8.
      WHEN `Edm.Decimal`.
        CREATE DATA result TYPE decfloat34.
      WHEN `Edm.Double`.
        CREATE DATA result TYPE f.
      WHEN `Edm.Boolean`.
        CREATE DATA result TYPE abap_bool.
      WHEN `Edm.Date`.
        CREATE DATA result TYPE d.
      WHEN `Edm.TimeOfDay`.
        CREATE DATA result TYPE t.
      WHEN `Edm.DateTimeOffset`.
        CREATE DATA result TYPE utclong.
      WHEN `Edm.Guid`.
        CREATE DATA result TYPE x LENGTH 16.
      WHEN `Edm.Binary`.
        CREATE DATA result TYPE xstring.
      WHEN OTHERS.
        CREATE DATA result TYPE string.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
