CLASS lcl_authority DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_acap_authority.
    DATA granted TYPE abap_bool.
    DATA last_object TYPE string.
    DATA last_fields TYPE string_table.
ENDCLASS.

CLASS lcl_authority IMPLEMENTATION.
  METHOD zif_acap_authority~check.
    last_object = object.
    last_fields = fields.
    result = granted.
  ENDMETHOD.
ENDCLASS.


CLASS ltc_access DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS open_entity FOR TESTING RAISING cx_static_check.
    METHODS granted FOR TESTING RAISING cx_static_check.
    METHODS refused FOR TESTING RAISING cx_static_check.
    METHODS fail_closed FOR TESTING RAISING cx_static_check.
    METHODS requires FOR TESTING RAISING cx_static_check.
    METHODS target_with_auth FOR TESTING RAISING cx_static_check.
    METHODS status_of
      IMPORTING access        TYPE REF TO zcl_acap_access
                entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE i.
ENDCLASS.


CLASS ltc_access IMPLEMENTATION.

  METHOD status_of.
    TRY.
        access->check( entity = entity activity = zcl_acap_access=>activity-change ).
        result = 0.
      CATCH zcx_axp_http_error INTO DATA(error).
        result = error->status.
    ENDTRY.
  ENDMETHOD.


  METHOD open_entity.
    " no @auth: not asked
    DATA(authority) = NEW lcl_authority( ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status_of( access = NEW zcl_acap_access( authority ) entity = VALUE #( name = `A` ) ) ).
    cl_abap_unit_assert=>assert_initial( authority->last_object ).
  ENDMETHOD.


  METHOD granted.
    DATA(authority) = NEW lcl_authority( ).
    authority->granted = abap_true.
    cl_abap_unit_assert=>assert_equals(
      exp = 0
      act = status_of( access = NEW zcl_acap_access( authority )
                       entity = VALUE #( name = `A` auth = `zacap_a` auth_ids = VALUE #( ( `AREA=DEMO` ) ) ) ) ).
    " the object in capitals, the activity first, then the fixed fields
    cl_abap_unit_assert=>assert_equals( exp = `ZACAP_A` act = authority->last_object ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `ACTVT=02` ) ( `AREA=DEMO` ) ) act = authority->last_fields ).
  ENDMETHOD.


  METHOD refused.
    DATA(authority) = NEW lcl_authority( ).
    cl_abap_unit_assert=>assert_equals(
      exp = 403
      act = status_of( access = NEW zcl_acap_access( authority ) entity = VALUE #( name = `A` auth = `zacap_a` ) ) ).
  ENDMETHOD.


  METHOD requires.
    DATA(authority) = NEW lcl_authority( ).
    DATA(entity) = VALUE zif_acap_model=>ty_entity( name     = `A`
                                                    requires = VALUE #( ( object = `zacap_b` fields = VALUE #( ( `AREA=X` ) ) ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 403 act = status_of( access = NEW zcl_acap_access( authority ) entity = entity ) ).
    cl_abap_unit_assert=>assert_equals( exp = `ZACAP_B` act = authority->last_object ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `ACTVT=02` ) ( `AREA=X` ) ) act = authority->last_fields ).
    " no implementation given: refused
    cl_abap_unit_assert=>assert_equals( exp = 403 act = status_of( access = NEW zcl_acap_access( ) entity = entity ) ).
    authority->granted = abap_true.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status_of( access = NEW zcl_acap_access( authority ) entity = entity ) ).
    " any of several is enough, and every user is an authenticated user
    authority->granted = abap_false.
    APPEND VALUE #( ) TO entity-requires.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status_of( access = NEW zcl_acap_access( authority ) entity = entity ) ).
  ENDMETHOD.


  METHOD target_with_auth.
    " a filter or sort over a path must not tell what the user may not read
    DATA(service) = VALUE zif_acap_model=>ty_service( entities = VALUE #( ( name = `A` auth = `zacap_a` ) ( name = `B` ) ) ).
    DATA(authority) = NEW lcl_authority( ).
    DATA(access) = NEW zcl_acap_access( authority ).
    access->check_targets( service = service targets = VALUE #( ( `B` ) ) ).
    TRY.
        access->check_targets( service = service targets = VALUE #( ( `B` ) ( `A` ) ) ).
        cl_abap_unit_assert=>fail( `A is not readable` ).
      CATCH zcx_axp_http_error INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( exp = 403 act = error->status ).
    ENDTRY.
    authority->granted = abap_true.
    access->check_targets( service = service targets = VALUE #( ( `A` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `ACTVT=03` ) ) act = authority->last_fields ).
  ENDMETHOD.


  METHOD fail_closed.
    " no implementation given: an entity with @auth is refused, one without is open
    cl_abap_unit_assert=>assert_equals( exp = 403 act = status_of( access = NEW zcl_acap_access( ) entity = VALUE #( name = `A` auth = `zacap_a` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = status_of( access = NEW zcl_acap_access( ) entity = VALUE #( name = `A` ) ) ).
  ENDMETHOD.

ENDCLASS.
