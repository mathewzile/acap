INTERFACE zif_acap_url
  PUBLIC .

  TYPES:
    BEGIN OF ty_key,
      "! ABAP field name
      field     TYPE string,
      "! The value as written, without quotes
      literal   TYPE string,
      "! True if it was written in quotes
      is_string TYPE abap_bool,
    END OF ty_key.
  TYPES ty_keys TYPE STANDARD TABLE OF ty_key WITH EMPTY KEY.

  TYPES:
    BEGIN OF ty_resource,
      entity    TYPE string,
      has_key   TYPE abap_bool,
      keys      TYPE ty_keys,
      "! ABAP field name when a single property is asked for
      property  TYPE string,
      "! .../$count
      count     TYPE abap_bool,
      "! .../property/$value
      raw_value TYPE abap_bool,
      "! Number of path segments
      depth     TYPE i,
      "! Orders('A')/Items: the name of the composition; entity and keys stay those of the parent
      nav       TYPE string,
      "! Orders('A')/Items(...): the key of the child
      nav_has_key TYPE abap_bool,
      nav_keys  TYPE ty_keys,
      "! Name of the action or function the path calls; entity and keys then are those it is bound to (empty if unbound)
      operation TYPE string,
      "! The text between the parentheses of a function call: a=1,b='x'
      op_args   TYPE string,
    END OF ty_resource.

  TYPES:
    "! A property of $compute: an expression the database works out
    BEGIN OF ty_computed,
      "! name the client gave it
      name   TYPE string,
      "! column it is read into: cmp1, cmp2, ...
      column TYPE string,
      sql    TYPE string,
      edm    TYPE string,
      "! true when $select asks for it, or there is no $select
      shown  TYPE abap_bool,
    END OF ty_computed.
  TYPES ty_computeds TYPE STANDARD TABLE OF ty_computed WITH EMPTY KEY.

  TYPES:
    BEGIN OF ty_order,
      "! ABAP field name; with via the OData name of a property of the target of the association
      field      TYPE string,
      "! $orderby=Project/Owner/name: the to-one associations, joined with /; empty for a property of the entity itself
      via        TYPE string,
      descending TYPE abap_bool,
      "! true when field is the column of a $compute property
      computed   TYPE abap_bool,
    END OF ty_order.
  TYPES ty_orders TYPE STANDARD TABLE OF ty_order WITH EMPTY KEY.

  TYPES:
    BEGIN OF ty_expand,
      "! name of the composition
      name    TYPE string,
      "! the text between the parentheses, with ; between options; empty if none
      options TYPE string,
      "! Tasks/$count: only the number of children; Tasks/$ref or Project/$ref: only their ids; empty: the entities
      kind      TYPE c LENGTH 1,
    END OF ty_expand.
  TYPES ty_expands TYPE STANDARD TABLE OF ty_expand WITH EMPTY KEY.

  TYPES:
    BEGIN OF ty_options,
      "! One level of $expand
      expand    TYPE ty_expands,
      "! ABAP field names; empty means all
      select    TYPE string_table,
      orderby   TYPE ty_orders,
      "! The $filter text, decoded; empty if there is none
      filter    TYPE string,
      "! The $search text, decoded; empty if there is none
      search    TYPE string,
      has_top   TYPE abap_bool,
      top       TYPE i,
      skip      TYPE i,
      count     TYPE abap_bool,
      "! Rows the client already got from a server-driven page
      skiptoken TYPE i,
      "! The query string without $skiptoken, as received
      link_base TYPE string,
      "! $compute
      computed  TYPE ty_computeds,
      "! What to read instead of the entity when expressions have paths or counts: the entity with a property for each
      "! (ZCL_ACAP_REACH); else initial. targets: the entities they reach into
      entity    TYPE zif_acap_model=>ty_entity,
      targets   TYPE string_table,
      "! $apply; with it, $select, $orderby and $compute speak of its result and are kept as text
      apply         TYPE string,
      apply_select  TYPE string,
      apply_orderby TYPE string,
      apply_compute TYPE string,
    END OF ty_options.

ENDINTERFACE.
