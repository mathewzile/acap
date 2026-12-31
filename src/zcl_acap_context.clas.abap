"! What a handler gets to see of a create, update or delete. data and old point to rows of the
"! table entity (assign them to a field-symbol; fields are the ABAP names of the table)
CLASS zcl_acap_context DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! create, update or delete: the constants of zif_acap_handler=>event
    DATA event TYPE string READ-ONLY.
    DATA entity TYPE zif_acap_model=>ty_entity READ-ONLY.
    DATA request TYPE REF TO zif_axp_request READ-ONLY.
    "! The row as it is written (create, update) or is about to go (delete).
    "! A before handler may change it
    DATA data TYPE REF TO data READ-ONLY.
    "! The row as it was before an update or delete; not bound for create
    DATA old TYPE REF TO data READ-ONLY.
    "! An on handler sets this when it did the write itself; ACAP then does not
    DATA handled TYPE abap_bool.

    TYPES:
      BEGIN OF ty_param_value,
        name  TYPE string,
        "! As text; a list or a structure as JSON
        value TYPE string,
        "! What param_data( ) reads
        node  TYPE REF TO zif_axp_json_node,
        type  TYPE zif_acap_model=>ty_param,
      END OF ty_param_value,
      ty_param_values TYPE STANDARD TABLE OF ty_param_value WITH EMPTY KEY,
      ty_key_lists    TYPE STANDARD TABLE OF zif_acap_url=>ty_keys WITH EMPTY KEY.

    "! Action or function only: the values of the parameters that were sent, as text (a string as it is,
    "! a number as 12.5, a boolean as true or false)
    DATA params TYPE ty_param_values READ-ONLY.
    "! Action or function bound to an entity: the keys of the entity it is called on
    DATA bound_keys TYPE zif_acap_url=>ty_keys READ-ONLY.
    "! What the handler returns (see set_result and set_result_keys)
    DATA result_values TYPE string_table READ-ONLY.
    DATA result_keys TYPE ty_key_lists READ-ONLY.
    DATA result_set TYPE abap_bool READ-ONLY.
    "! What set_result_data( ) got
    DATA result_data TYPE REF TO data READ-ONLY.

    "! After read: the rows that were read, as a standard table of the table entity (assign it to a field-symbol).
    "! The row number of set_virtual is the index in this table. The rows are all rows of one read (a page, or the
    "! children of an $expand): fill the values for all of them with one database access.
    DATA rows TYPE REF TO data READ-ONLY.
    TYPES:
      BEGIN OF ty_virtual,
        row   TYPE i,
        name  TYPE string,
        value TYPE REF TO data,
      END OF ty_virtual,
      "! hashed: an after read handler sets one value per row and property, the reader looks each one up
      ty_virtuals TYPE HASHED TABLE OF ty_virtual WITH UNIQUE KEY row name.
    DATA virtuals TYPE ty_virtuals READ-ONLY.

    METHODS constructor
      IMPORTING event      TYPE string
                entity     TYPE zif_acap_model=>ty_entity
                request    TYPE REF TO zif_axp_request
                data       TYPE REF TO data OPTIONAL
                rows       TYPE REF TO data OPTIONAL
                old        TYPE REF TO data OPTIONAL
                messages   TYPE REF TO zcl_acap_messages OPTIONAL
                params     TYPE ty_param_values OPTIONAL
                bound_keys TYPE zif_acap_url=>ty_keys OPTIONAL
                service    TYPE zif_acap_model=>ty_service OPTIONAL.

    "! The value of a parameter as ABAP data: a structure for a declared type or an entity, a standard table for a
    "! list, else a single field. Components are found by name, whatever the capitals and underscores. data is initial
    "! when the parameter was not sent. The value has been checked against its type before the handler is called.
    METHODS param_data
      IMPORTING name TYPE string
      EXPORTING data TYPE any
      RAISING   zcx_axp_http_error.

    "! The result of an action or function as ABAP data: a structure for a declared type or an entity (which then
    "! need not exist as a row), a table for a list, else a single value.
    METHODS set_result_data
      IMPORTING data TYPE any.

    "! The value of a parameter as text; empty if it was not sent
    METHODS param
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS has_param
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    "! The result of an action or function that returns a type such as String or Decimal. Call it once for a
    "! single value, for each item for a collection. Write the value as text: 12.5, true, 2026-12-31, abc.
    METHODS set_result
      IMPORTING value TYPE string.

    "! The result of an action or function that returns an entity: the key of the row, as the field names of the
    "! table entity with the value (field = 'project_id' literal = 'P1' is_string = abap_true). Call it for
    "! each item for a collection. An action bound to an entity that returns the same entity needs no call:
    "! the entity it was called on is returned.
    METHODS set_result_keys
      IMPORTING keys TYPE zif_acap_url=>ty_keys.

    "! Adds a message to the answer. severity: zcl_acap_messages=>severity-success, info, warning or error.
    "! A success, info or warning goes to the sap-messages header of the response. An error refuses the request
    "! (400) when the handler returns, and the whole request is rolled back. target is the property the message is
    "! about, in its OData name (endDate).
    METHODS message
      IMPORTING severity TYPE i
                text     TYPE string
                target   TYPE string OPTIONAL
                code     TYPE string OPTIONAL.

    "! After read: the value of a virtual property (@virtual in the declaration) of one row. name is the field name as
    "! written in the declaration (open_tasks); the value is any ABAP value that fits the declared type.
    "! A virtual property that no handler sets reads null.
    METHODS set_virtual
      IMPORTING row   TYPE i
                name  TYPE string
                value TYPE any.

  PRIVATE SECTION.
    DATA messages TYPE REF TO zcl_acap_messages.
    DATA service TYPE zif_acap_model=>ty_service.
ENDCLASS.



CLASS zcl_acap_context IMPLEMENTATION.

  METHOD constructor.
    me->event = event.
    me->entity = entity.
    me->request = request.
    me->data = data.
    me->rows = rows.
    me->old = old.
    me->messages = COND #( WHEN messages IS BOUND THEN messages ELSE NEW zcl_acap_messages( ) ).
    me->params = params.
    me->bound_keys = bound_keys.
    me->service = service.
  ENDMETHOD.


  METHOD param_data.
    CLEAR data.
    READ TABLE params INTO DATA(param) WITH KEY name = name.
    IF sy-subrc = 0 AND param-node IS BOUND.
      zcl_acap_structure=>take( param = param-type node = param-node service = service path = name target = REF #( data ) ).
    ENDIF.
  ENDMETHOD.


  METHOD set_result_data.
    CREATE DATA result_data LIKE data.
    result_data->* = data.
    result_set = abap_true.
  ENDMETHOD.


  METHOD param.
    result = VALUE #( params[ name = name ]-value OPTIONAL ).
  ENDMETHOD.


  METHOD has_param.
    result = xsdbool( line_exists( params[ name = name ] ) ).
  ENDMETHOD.


  METHOD set_result.
    APPEND value TO result_values.
    result_set = abap_true.
  ENDMETHOD.


  METHOD set_result_keys.
    APPEND keys TO result_keys.
    result_set = abap_true.
  ENDMETHOD.


  METHOD set_virtual.
    " a name that is no @virtual property of the entity is a mistake of the handler
    ASSERT line_exists( entity-fields[ name = to_lower( name ) virtual = abap_true ] ).
    DATA copy TYPE REF TO data.
    CREATE DATA copy LIKE value.
    copy->* = value.
    DATA(key) = to_lower( name ).
    ASSIGN virtuals[ row = row name = key ] TO FIELD-SYMBOL(<set>).
    IF sy-subrc = 0.
      <set>-value = copy.
    ELSE.
      INSERT VALUE #( row = row name = key value = copy ) INTO TABLE virtuals.
    ENDIF.
  ENDMETHOD.


  METHOD message.
    messages->add( severity = severity text = text target = target code = code ).
  ENDMETHOD.

ENDCLASS.
