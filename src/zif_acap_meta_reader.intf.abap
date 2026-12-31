INTERFACE zif_acap_meta_reader
  PUBLIC .

  TYPES:
    "! length: characters for C and N, bytes for everything else
    BEGIN OF ty_meta_field,
      name      TYPE string,
      type_kind TYPE abap_typekind,
      length    TYPE i,
      decimals  TYPE i,
      "! A character of length 1 typed with a flag data element (abap_boolean): OData Boolean, X is true
      is_boolean TYPE abap_bool,
    END OF ty_meta_field,
    ty_meta_fields TYPE STANDARD TABLE OF ty_meta_field WITH EMPTY KEY.

  "! The data fields of a table entity, in order; no associations, no client field
  METHODS read
    IMPORTING source        TYPE string
    RETURNING VALUE(result) TYPE ty_meta_fields
    RAISING   zcx_acap_declaration.

  "! True when the table entity has this CDS association and its target has the field
  METHODS has_association
    IMPORTING source        TYPE string
              name          TYPE string
              target_field  TYPE string
    RETURNING VALUE(result) TYPE abap_bool.

ENDINTERFACE.
