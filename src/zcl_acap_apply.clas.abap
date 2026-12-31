"! $apply (OData Data Aggregation). The whole request is one statement run by the database: a dynamic
"! WITH in which each transformation is a common table expression reading the one before. Only the rows
"! of the answer come back. A sequence run per group is the same SQL with the group as partition.
CLASS zcl_acap_apply DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES ty_amount TYPE p LENGTH 16 DECIMALS 6.
    TYPES:
      "! The row every step reads into: typed slots, since the database only reads an internal table
      "! whose row type is known when the program is written. ridx: the position, xset: which shape
      BEGIN OF ty_values,
        ridx TYPE i,
        xset TYPE i,
        n01 TYPE ty_amount, n02 TYPE ty_amount, n03 TYPE ty_amount, n04 TYPE ty_amount, n05 TYPE ty_amount,
        n06 TYPE ty_amount, n07 TYPE ty_amount, n08 TYPE ty_amount, n09 TYPE ty_amount, n10 TYPE ty_amount,
        n11 TYPE ty_amount, n12 TYPE ty_amount, n13 TYPE ty_amount, n14 TYPE ty_amount, n15 TYPE ty_amount,
        n16 TYPE ty_amount, n17 TYPE ty_amount, n18 TYPE ty_amount, n19 TYPE ty_amount, n20 TYPE ty_amount,
        n21 TYPE ty_amount, n22 TYPE ty_amount, n23 TYPE ty_amount, n24 TYPE ty_amount, n25 TYPE ty_amount,
        n26 TYPE ty_amount, n27 TYPE ty_amount, n28 TYPE ty_amount, n29 TYPE ty_amount, n30 TYPE ty_amount,
        f01 TYPE f, f02 TYPE f, f03 TYPE f, f04 TYPE f, f05 TYPE f,
        f06 TYPE f, f07 TYPE f, f08 TYPE f, f09 TYPE f, f10 TYPE f,
        t01 TYPE c LENGTH 128, t02 TYPE c LENGTH 128, t03 TYPE c LENGTH 128, t04 TYPE c LENGTH 128,
        t05 TYPE c LENGTH 128, t06 TYPE c LENGTH 128, t07 TYPE c LENGTH 128, t08 TYPE c LENGTH 128,
        t09 TYPE c LENGTH 128, t10 TYPE c LENGTH 128, t11 TYPE c LENGTH 128, t12 TYPE c LENGTH 128,
        t13 TYPE c LENGTH 128, t14 TYPE c LENGTH 128, t15 TYPE c LENGTH 128, t16 TYPE c LENGTH 128,
        t17 TYPE c LENGTH 128, t18 TYPE c LENGTH 128, t19 TYPE c LENGTH 128, t20 TYPE c LENGTH 128,
        d01 TYPE d, d02 TYPE d, d03 TYPE d, d04 TYPE d, d05 TYPE d, d06 TYPE d, d07 TYPE d, d08 TYPE d,
        m01 TYPE t, m02 TYPE t, m03 TYPE t, m04 TYPE t, m05 TYPE t,
        u01 TYPE utclong, u02 TYPE utclong, u03 TYPE utclong, u04 TYPE utclong, u05 TYPE utclong, u06 TYPE utclong,
        x01 TYPE x LENGTH 16, x02 TYPE x LENGTH 16, x03 TYPE x LENGTH 16, x04 TYPE x LENGTH 16,
        x05 TYPE x LENGTH 16, x06 TYPE x LENGTH 16, x07 TYPE x LENGTH 16, x08 TYPE x LENGTH 16,
        s01 TYPE string, s02 TYPE string, s03 TYPE string, s04 TYPE string, s05 TYPE string,
      END OF ty_values.
    "! missing: X for each slot that is NULL on the database; the slot itself is then initial
    TYPES ty_row TYPE ty_values WITH INDICATORS missing TYPE abap_bool.
    TYPES ty_rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.
    TYPES:
      "! name: the property (Project/name for a grouped path); slot: the component of ty_row; sql: how
      "! the next step reads it
      BEGIN OF ty_column,
        name     TYPE string,
        slot     TYPE string,
        sql      TYPE string,
        edm      TYPE string,
        length   TYPE i,
        decimals TYPE i,
        hidden   TYPE abap_bool,
        "! NULL is shown as null: a field of another entity, a computed value, an aggregate of no values. A
        "! column of the entity's own table is never null, as in a read without $apply
        nullable TYPE abap_bool,
        "! Of an amount: the name of the column with its currency or unit
        unit     TYPE string,
      END OF ty_column.
    TYPES ty_columns TYPE STANDARD TABLE OF ty_column WITH EMPTY KEY.
    TYPES ty_shapes TYPE STANDARD TABLE OF ty_columns WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_request,
        apply      TYPE string,
        "! a condition on the entity that always holds: the children of a parent
        extra      TYPE string,
        "! with extra: the path of these children, such as Orders('A')/Items
        context    TYPE string,
        "! $compute, $filter and $orderby of the request: they work on the result of $apply
        compute    TYPE string,
        filter     TYPE string,
        search     TYPE string,
        orderby    TYPE string,
        "! ABAP names of fields: everything happens once for each combination of their values ($apply inside $expand)
        per        TYPE string_table,
        skip       TYPE i,
        "! most rows to return
        take       TYPE i,
        count      TYPE abap_bool,
      END OF ty_request.
    TYPES:
      BEGIN OF ty_result,
        "! the columns of each kind of row; a row says its kind in xset
        shapes     TYPE ty_shapes,
        "! columns that $expand needs and no client sees
        hidden     TYPE ty_columns,
        rows       TYPE ty_rows,
        "! The slots of the fields of per
        per        TYPE string_table,
        total      TYPE i,
        "! true when the rows are not entities of the set any more
        aggregated TYPE abap_bool,
        "! the value of $expand that expand( ) transformations ask for
        expand     TYPE string,
      END OF ty_result.

    "! Most common table expressions of one request: concat( ) and rollup( ) inside each other multiply them
    CONSTANTS max_queries TYPE i VALUE 60.

    METHODS constructor
      IMPORTING service TYPE zif_acap_model=>ty_service
                entity  TYPE zif_acap_model=>ty_entity
                access  TYPE REF TO zcl_acap_access.

    METHODS run
      IMPORTING request       TYPE ty_request
      RETURNING VALUE(result) TYPE ty_result
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_join,
        path  TYPE string,
        alias TYPE string,
        text  TYPE string,
      END OF ty_join.
    TYPES:
      BEGIN OF ty_sort,
        slot       TYPE string,
        descending TYPE abap_bool,
      END OF ty_sort.
    TYPES ty_sorts TYPE STANDARD TABLE OF ty_sort WITH EMPTY KEY.
    TYPES:
      "! base: the rows are still those of the table, with conditions, joins and computed expressions
      "! waiting to be put into a query. Otherwise name is the query that holds them
      BEGIN OF ty_state,
        base         TYPE abap_bool,
        name         TYPE string,
        filters      TYPE string_table,
        restrictions TYPE string_table,
        computed     TYPE zif_acap_url=>ty_computeds,
        joins        TYPE STANDARD TABLE OF ty_join WITH EMPTY KEY,
        columns      TYPE ty_columns,
        "! one list of columns per kind of row, after concat( ) or rollup( ); empty: the columns not hidden
        shapes       TYPE ty_shapes,
        order        TYPE ty_sorts,
        "! the slots of the groups a sequence runs in
        partition    TYPE string_table,
        aggregated   TYPE abap_bool,
        expand       TYPE string,
        "! No node is here without its ancestors, so the tree of these rows is a part of the whole tree
        closed       TYPE abap_bool,
      END OF ty_state.
    TYPES ty_states TYPE STANDARD TABLE OF ty_state WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_aggregate,
        method  TYPE string,
        operand TYPE string,
        alias   TYPE string,
        of      TYPE ty_column,
        "! Without a method in the request: the one that @Aggregation.default declares
        custom  TYPE abap_bool,
        "! The column with the currency or unit of the operand
        unit    TYPE ty_column,
      END OF ty_aggregate.
    TYPES:
      BEGIN OF ty_slot,
        key  TYPE string,
        slot TYPE string,
      END OF ty_slot.

    TYPES ty_slots TYPE STANDARD TABLE OF ty_slot WITH EMPTY KEY.
    TYPES:
      "! What belongs to the entity of the request, while join( ) works on another one
      BEGIN OF ty_kept,
        entity      TYPE zif_acap_model=>ty_entity,
        slots       TYPE ty_slots,
        extra       TYPE string,
        in_parent   TYPE abap_bool,
        restriction TYPE string,
      END OF ty_kept.

    DATA service TYPE zif_acap_model=>ty_service.
    DATA entity TYPE zif_acap_model=>ty_entity.
    DATA access TYPE REF TO zcl_acap_access.
    DATA slots TYPE ty_slots.
    DATA hidden_count TYPE i.

    METHODS bad
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    METHODS unsupported
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    "! n numbers, f floats, t short text, s long text, d date, m time, u time stamp, x GUID; empty: not carried
    METHODS category
      IMPORTING edm           TYPE string
                length        TYPE i
      RETURNING VALUE(result) TYPE string.
    "! The same name and category always get the same slot, so that rows of two branches line up
    METHODS slot_for
      IMPORTING name          TYPE string
                edm           TYPE string
                length        TYPE i
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS start
      IMPORTING extra         TYPE string
      RETURNING VALUE(result) TYPE ty_state
      RAISING   zcx_axp_http_error.
    METHODS chain
      IMPORTING text  TYPE string
                depth TYPE i
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    METHODS step
      IMPORTING text  TYPE string
                depth TYPE i
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    METHODS add_filter
      IMPORTING text  TYPE string
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    METHODS add_search
      IMPORTING text  TYPE string
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! The SQL of $compute items, for the entity or for the rows the steps so far have made
    METHODS compute_items
      IMPORTING state         TYPE ty_state
                text          TYPE string
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_computeds
      RAISING   zcx_axp_http_error.
    METHODS add_compute
      IMPORTING text  TYPE string
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    METHODS add_expand
      IMPORTING args          TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS group_by
      IMPORTING args  TYPE string
                depth TYPE i
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! One GROUP BY: the partition, and the aggregates of items (the text inside aggregate( ))
    METHODS aggregate
      IMPORTING items TYPE string
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! aggregate( ) with from: grouped more finely first, then one property after the other is aggregated away
    METHODS aggregate_by_steps
      IMPORTING items TYPE string_table
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! Joins the paths in front of with: later, when the rows come from a query, they cannot be reached
    METHODS join_paths
      IMPORTING text  TYPE string
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! join( ) and outerjoin( ): a row for each pair of an entity and one it is related to
    METHODS join_related
      IMPORTING args  TYPE string
                outer TYPE abap_bool
                depth TYPE i
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! The slot of a field that links entities; one that is no property gets a hidden column
    METHODS link_slot
      IMPORTING field         TYPE string
      CHANGING  state         TYPE ty_state
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS top_of
      IMPORTING name  TYPE string
                args  TYPE string
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! The first rows in the current order, or the rows after them; per partition
    METHODS limit
      IMPORTING rows  TYPE i
                after TYPE abap_bool DEFAULT abap_false
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! UNION ALL of the branches; a column a branch does not have is NULL there
    METHODS union
      IMPORTING branches      TYPE ty_states
      RETURNING VALUE(result) TYPE ty_state
      RAISING   zcx_axp_http_error.
    METHODS shapes_of
      IMPORTING state         TYPE ty_state
      RETURNING VALUE(result) TYPE ty_shapes.
    "! Puts the conditions, joins and expressions collected on the table into the first query
    METHODS flush
      CHANGING state TYPE ty_state
      RAISING  zcx_axp_http_error.
    "! Adds columns computed from those of the current query
    METHODS extend
      IMPORTING added TYPE ty_columns
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! exposes: what stands behind the query; &amp; is replaced by the name of the query itself
    METHODS add_query
      IMPORTING body          TYPE string
                exposes       TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! The select list that hands every column of the current query on
    METHODS pass
      IMPORTING state         TYPE ty_state
      RETURNING VALUE(result) TYPE string.
    METHODS sort_text
      IMPORTING order         TYPE ty_sorts
      RETURNING VALUE(result) TYPE string.
    METHODS window
      IMPORTING state         TYPE ty_state
                order         TYPE ty_sorts OPTIONAL
      RETURNING VALUE(result) TYPE string.
    "! Runs the queries collected, followed by main
    METHODS read
      IMPORTING main          TYPE string
                rows          TYPE i
                skip          TYPE i DEFAULT 0
      RETURNING VALUE(result) TYPE ty_rows
      RAISING   zcx_axp_http_error.
    "! The column of a property or path; a path through to-one associations adds the joins
    METHODS column
      IMPORTING name          TYPE string
      CHANGING  state         TYPE ty_state
      RETURNING VALUE(result) TYPE ty_column
      RAISING   zcx_axp_http_error.
    "! The column of an expression: a property, a path or anything $compute can work out (then hidden)
    METHODS term
      IMPORTING text          TYPE string
      CHANGING  state         TYPE ty_state
      RETURNING VALUE(result) TYPE ty_column
      RAISING   zcx_axp_http_error.
    METHODS sql
      IMPORTING state         TYPE ty_state
                text          TYPE string
      RETURNING VALUE(result) TYPE string.
    "! The columns as an entity, for the $filter and $compute parsers working on rows
    METHODS as_entity
      IMPORTING state         TYPE ty_state
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_entity.
    METHODS rewrite
      IMPORTING state         TYPE ty_state
                text          TYPE string
      RETURNING VALUE(result) TYPE string.
    "! The keys of the entity, so that limits and pages are stable
    METHODS default_order
      IMPORTING state         TYPE ty_state
      RETURNING VALUE(result) TYPE ty_sorts.
    "! Makes the items (expression asc/desc) the order, the order before them breaking ties
    METHODS order_of
      IMPORTING items TYPE string_table
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    TYPES:
      "! A node of ExpandLevels, as the statement reads it (+rt). step: which transformation names it; levels: how
      "! many levels below it are shown; the id is in the column of its kind: t_id text, n_id number, x_id GUID.
      "! The nodes of OWN_TREE( ) go the same way, with what TREE( ) says of them. zup, zdown: how far the nearest row
      "! of start above and below is
      BEGIN OF ty_expand,
        step   TYPE i,
        t_id   TYPE c LENGTH 128,
        n_id   TYPE ty_amount,
        x_id   TYPE x LENGTH 16,
        levels TYPE i,
        zrank  TYPE i,
        zlevel TYPE i,
        zlast  TYPE i,
        zstart TYPE i,
        zup    TYPE i,
        zdown  TYPE i,
      END OF ty_expand.
    TYPES ty_expands TYPE STANDARD TABLE OF ty_expand WITH EMPTY KEY.
    "! The id of a node, in the column of its kind
    METHODS node_of
      IMPORTING id            TYPE string
                kind          TYPE string
      RETURNING VALUE(result) TYPE ty_expand
      RAISING   zcx_axp_http_error.
    TYPES:
      "! A node and its parent, read for OWN_TREE( )
      BEGIN OF ty_node,
        t_id   TYPE c LENGTH 128,
        t_up   TYPE c LENGTH 128,
        n_id   TYPE ty_amount,
        n_up   TYPE ty_amount,
        x_id   TYPE x LENGTH 16,
        x_up   TYPE x LENGTH 16,
        zsib   TYPE i,
        zstart TYPE i,
      END OF ty_node.
    TYPES ty_nodes TYPE STANDARD TABLE OF ty_node WITH EMPTY KEY.
    CONSTANTS nowhere TYPE i VALUE 9999999.
    "! The request, for the tree of the children of a parent
    DATA extra TYPE string.
    DATA context TYPE string.
    DATA in_parent TYPE abap_bool.
    "! The request asks for active entities only, whatever drafts there are
    DATA only_active TYPE abap_bool.
    "! The last query of OWN_TREE( )
    DATA own_query TYPE string.
    "! Whether the user has drafts that are new nodes, or that have another parent than the active entity
    METHODS is_moved
      RETURNING VALUE(result) TYPE abap_bool.
    "! The same as TREE( ), worked out here: the database can build a tree over the associations of a table entity
    "! only, and the drafts are in another table
    METHODS own_tree
      IMPORTING rows          TYPE ty_state
                start         TYPE ty_state OPTIONAL
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS read_nodes
      IMPORTING main          TYPE string
      RETURNING VALUE(result) TYPE ty_nodes
      RAISING   zcx_axp_http_error.
    CLASS-METHODS rank_nodes
      IMPORTING nodes         TYPE ty_nodes
                kind          TYPE string
                step          TYPE i
      RETURNING VALUE(result) TYPE ty_expands.
    METHODS is_context
      IMPORTING nodes         TYPE string
      RETURNING VALUE(result) TYPE abap_bool
      RAISING   zcx_axp_http_error.

    CONSTANTS sap_top_levels TYPE string VALUE `com.sap.vocabularies.Hierarchy.v1.TopLevels`.
    CONSTANTS all_levels TYPE i VALUE 1000000.

    "! ancestors( ) and descendants( )
    METHODS relatives
      IMPORTING name  TYPE string
                args  TYPE string
                depth TYPE i
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    METHODS traverse
      IMPORTING args  TYPE string
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! The function a tree table of UI5 calls: the first levels, single nodes expanded or collapsed
    METHODS top_levels
      IMPORTING args  TYPE string
      CHANGING  state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! The nodes, the qualifier and the node property of a request are those of the entity
    METHODS check_hierarchy
      IMPORTING nodes     TYPE string
                qualifier TYPE string
                property  TYPE string
      RAISING   zcx_axp_http_error.
    "! The rows are still entities, one for each node
    METHODS check_nodes
      IMPORTING state TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! Every entity the user may see, in the order given
    METHODS whole
      IMPORTING order         TYPE string_table OPTIONAL
      RETURNING VALUE(result) TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! The column of the node property
    METHODS node_slot
      IMPORTING state         TYPE ty_state
      RETURNING VALUE(result) TYPE string.
    "! Adds the query that makes a tree of the rows, siblings in the order of the rows. Its columns: znode, zrank
    "! (from 1, parents first), zlevel (from 1), zlast (the rank of the last node below) and zstart (1: a row of
    "! start). A row whose parent is not among the rows is a root; rows in a ring hang on no root and are left out
    METHODS tree
      IMPORTING rows          TYPE ty_state
                start         TYPE ty_state OPTIONAL
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! Keeps the rows whose node is shown, and adds what the tree says of each. shown: the SQL condition, on the
    "! node h and what joins add. sorted_by: rank or position
    METHODS attach
      IMPORTING tree      TYPE string
                shown     TYPE string
                joins     TYPE string OPTIONAL
                sorted_by TYPE string OPTIONAL
      CHANGING  state     TYPE ty_state
      RAISING   zcx_axp_http_error.
    "! The queries that main needs, in front of it: the database refuses one that nothing reads
    METHODS statement
      IMPORTING main          TYPE string
      RETURNING VALUE(result) TYPE string.
    DATA queries TYPE string_table.
    "! The values of the host variables of all conditions in the statement
    DATA values TYPE zcl_acap_filter=>ty_filter.
    "! The condition of the user on the entity
    DATA restriction TYPE string.
    DATA expands TYPE ty_expands.
    DATA expand_steps TYPE i.
ENDCLASS.



CLASS zcl_acap_apply IMPLEMENTATION.

  METHOD constructor.
    me->service = service.
    me->entity = entity.
    me->access = access.
  ENDMETHOD.


  METHOD bad.
    result = zcx_axp_http_error=>bad_request( message = message ).
  ENDMETHOD.


  METHOD unsupported.
    result = NEW #( status = 501 code = `NOT_IMPLEMENTED` message = message ).
  ENDMETHOD.


  METHOD category.
    result = SWITCH #( edm
      WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64` OR `Edm.Decimal` THEN `n`
      WHEN `Edm.Double` OR `Edm.Single` THEN `f`
      WHEN `Edm.Boolean` THEN `t`
      WHEN `Edm.String` THEN COND #( WHEN length > 0 AND length <= 128 THEN `t` ELSE `s` )
      WHEN `Edm.Date` THEN `d`
      WHEN `Edm.TimeOfDay` THEN `m`
      WHEN `Edm.DateTimeOffset` THEN `u`
      WHEN `Edm.Guid` THEN `x`
      ELSE `` ).
  ENDMETHOD.


  METHOD slot_for.
    DATA(kind) = category( edm = edm length = length ).
    DATA(key) = |{ kind } { name }|.
    result = VALUE #( slots[ key = key ]-slot OPTIONAL ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.
    DATA(used) = 0.
    LOOP AT slots INTO DATA(taken).
      IF substring( val = taken-slot len = 1 ) = kind.
        used = used + 1.
      ENDIF.
    ENDLOOP.
    result = |{ kind }{ used + 1 WIDTH = 2 ALIGN = RIGHT PAD = '0' }|.
    DATA row TYPE ty_row.
    ASSIGN COMPONENT result OF STRUCTURE row TO FIELD-SYMBOL(<slot>).
    IF sy-subrc <> 0.
      RAISE EXCEPTION unsupported( `$apply: too many properties of one type for one request` ).
    ENDIF.
    APPEND VALUE #( key = key slot = result ) TO slots.
  ENDMETHOD.


  METHOD start.
    result-base = abap_true.
    IF extra IS NOT INITIAL.
      APPEND extra TO result-restrictions.
    ENDIF.
    " virtual properties have no column, and binary values other than GUIDs are not carried
    LOOP AT entity-fields INTO DATA(field) WHERE virtual = abap_false.
      IF category( edm = field-edm length = field-length ) IS INITIAL.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( name     = field-prop
                      slot     = slot_for( name = field-prop edm = field-edm length = field-length )
                      sql      = |p~{ field-name }|
                      edm      = field-edm
                      length   = field-length
                      decimals = field-decimals
                      unit     = field-unit
                      nullable = xsdbool( field-missing IS NOT INITIAL ) ) TO result-columns.
    ENDLOOP.
    IF entity-draft-root IS NOT INITIAL.
      " the links to the administrative data and to the other version, and the parent of a node
      LOOP AT entity-hidden INTO field WHERE name = zcl_acap_draft_model=>uuid OR name = `zsibling`
                                          OR name = entity-hierarchy-parent_field.
        APPEND VALUE #( name   = |${ field-name }|
                        slot   = slot_for( name = |${ field-name }| edm = field-edm length = field-length )
                        sql    = |p~{ field-name }|
                        edm    = field-edm
                        length = field-length
                        hidden = abap_true ) TO result-columns.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD run.
    DATA(state) = start( request-extra ).
    " the condition of the user holds for the input of $apply, like the link to a parent
    values = access->restrict( entity = entity service = service ).
    restriction = values-where.
    extra = request-extra.
    context = request-context.
    " with a parent, the nodes are its children, or every entity when the request says so
    in_parent = xsdbool( extra IS NOT INITIAL AND NOT contains( val = request-apply pcre = |\\$root/{ entity-name }\\s*[,)]| ) ).
    IF entity-draft-root IS NOT INITIAL AND entity-hierarchy IS NOT INITIAL AND extra IS INITIAL
        AND contains( val = request-apply pcre = `\b(ancestors|descendants|traverse|TopLevels)\s*\(` ).
      " a node is in a tree once: a draft of the user takes the place of the active entity
      only_active = xsdbool( contains( val = request-apply pcre = `(?<!/)IsActiveEntity\s+eq\s+true` ) ).
      restriction = zcl_acap_query=>combine(
        first  = restriction
        second = COND #( WHEN only_active = abap_true THEN |p~{ zcl_acap_draft_model=>flag } = 'X'|
                         ELSE |( p~{ zcl_acap_draft_model=>flag } = ' ' OR p~{ zcl_acap_draft_model=>own_sibling } = ' ' )| ) ).
    ENDIF.
    IF restriction IS NOT INITIAL.
      APPEND restriction TO state-restrictions.
    ENDIF.
    state-closed = xsdbool( extra IS INITIAL OR in_parent = abap_true ).
    LOOP AT request-per INTO DATA(per_field).
      APPEND link_slot( EXPORTING field = per_field CHANGING state = state ) TO state-partition.
    ENDLOOP.
    result-per = state-partition.
    chain( EXPORTING text = request-apply depth = 0 CHANGING state = state ).
    IF request-compute IS NOT INITIAL.
      add_compute( EXPORTING text = request-compute CHANGING state = state ).
    ENDIF.
    IF request-filter IS NOT INITIAL.
      add_filter( EXPORTING text = request-filter CHANGING state = state ).
    ENDIF.
    IF request-search IS NOT INITIAL.
      add_search( EXPORTING text = request-search CHANGING state = state ).
    ENDIF.

    IF request-orderby IS NOT INITIAL.
      order_of( EXPORTING items = zcl_acap_url=>split_top( text = request-orderby separator = `,` ) CHANGING state = state ).
    ENDIF.
    flush( CHANGING state = state ).
    IF state-expand IS NOT INITIAL AND state-aggregated = abap_true.
      RAISE EXCEPTION bad( `$apply: expand( ) needs entities, which are gone after an aggregation` ).
    ENDIF.

    IF request-count = abap_true.
      DATA(counted) = read( main = |SELECT COUNT( * ) AS n01 FROM { state-name }| rows = 1 ).
      result-total = VALUE #( counted[ 1 ]-n01 OPTIONAL ).
    ENDIF.
    IF request-take > 0.
      " only what the row has a field for: not the technical zz and zp
      DATA(list) = VALUE string_table( ).
      LOOP AT state-columns INTO DATA(column) WHERE name <> `$zp`.
        APPEND |{ column-slot }| TO list.
      ENDLOOP.
      APPEND `xset` TO list.
      result-rows = read( main = |SELECT { concat_lines_of( table = list sep = `, ` ) } FROM { state-name } AS p ORDER BY { sort_text( state-order ) }|
                          rows = request-take
                          skip = request-skip ).
    ENDIF.
    LOOP AT result-rows ASSIGNING FIELD-SYMBOL(<row>).
      <row>-ridx = sy-tabix.
    ENDLOOP.
    result-shapes = shapes_of( state ).
    result-hidden = VALUE #( FOR one IN state-columns WHERE ( hidden = abap_true ) ( one ) ).
    result-aggregated = state-aggregated.
    result-expand = state-expand.
  ENDMETHOD.


  METHOD link_slot.
    READ TABLE entity-fields INTO DATA(link) WITH KEY name = field.
    DATA(name) = COND string( WHEN sy-subrc = 0 THEN link-prop ELSE |${ field }| ).
    result = VALUE #( state-columns[ name = name ]-slot OPTIONAL ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.
    IF state-base = abap_false OR NOT line_exists( entity-hidden[ name = field ] ).
      RAISE EXCEPTION bad( |$apply: the rows no longer have what links { entity-name } to other entities| ).
    ENDIF.
    " a column that only links use
    link = entity-hidden[ name = field ].
    result = slot_for( name = name edm = link-edm length = link-length ).
    APPEND VALUE #( name = name slot = result sql = |p~{ field }| edm = link-edm length = link-length hidden = abap_true ) TO state-columns.
  ENDMETHOD.


  METHOD join_related.
    DATA(parts) = zcl_acap_url=>split_top( text = args separator = `,` ).
    DATA(what) = condense( parts[ 1 ] ).
    FIND PCRE `^([A-Za-z_]\w*)\s+as\s+([A-Za-z_]\w*)$` IN what SUBMATCHES DATA(nav) DATA(alias).
    IF sy-subrc <> 0 OR lines( parts ) > 2.
      RAISE EXCEPTION bad( `$apply: write join(Items as Item) or join(Items as Item,<transformations>), outerjoin( ) likewise` ).
    ENDIF.
    IF state-aggregated = abap_true OR state-shapes IS NOT INITIAL.
      RAISE EXCEPTION bad( `$apply: join( ) needs entities, which are gone after an aggregation, concat( ) or another join( )` ).
    ENDIF.
    READ TABLE entity-collections INTO DATA(related) WITH KEY name = nav.
    IF sy-subrc <> 0.
      READ TABLE entity-associations INTO related WITH KEY name = nav.
      IF sy-subrc <> 0.
        RAISE EXCEPTION bad( |$apply: { entity-name } has no navigation property { nav }| ).
      ENDIF.
    ENDIF.
    IF line_exists( state-columns[ name = alias ] ).
      RAISE EXCEPTION bad( |$apply: { alias } is already a property| ).
    ENDIF.
    DATA own TYPE string_table.
    LOOP AT related-links INTO DATA(link).
      APPEND link_slot( EXPORTING field = link-parent_field CHANGING state = state ) TO own.
    ENDLOOP.
    flush( CHANGING state = state ).

    " the other entity is a request of its own, with the rights of the user on it. Its slots start from the first again
    DATA(kept) = VALUE ty_kept( entity = entity slots = slots extra = extra in_parent = in_parent restriction = restriction ).
    entity = service-entities[ name = related-target ].
    CLEAR: slots, extra, in_parent.
    access->check( entity = entity activity = zcl_acap_access=>activity-read ).
    CLEAR: values-where, values-targets.
    values = access->restrict( entity = entity service = service base = values ).
    restriction = values-where.
    DATA(other) = start( restriction ).
    DATA theirs TYPE string_table.
    LOOP AT related-links INTO link.
      APPEND link_slot( EXPORTING field = link-child_field CHANGING state = other ) TO theirs.
    ENDLOOP.
    IF lines( parts ) = 2.
      " they run for the related entities of each entity
      other-partition = theirs.
      chain( EXPORTING text = parts[ 2 ] depth = depth + 1 CHANGING state = other ).
    ENDIF.
    flush( CHANGING state = other ).
    entity = kept-entity.
    slots = kept-slots.
    extra = kept-extra.
    in_parent = kept-in_parent.
    restriction = kept-restriction.
    IF other-shapes IS NOT INITIAL AND lines( other-shapes ) > 1.
      RAISE EXCEPTION bad( `$apply: concat( ) and rollup( ) are not possible inside join( )` ).
    ENDIF.

    DATA list TYPE string_table.
    DATA added TYPE ty_columns.
    DATA(order) = state-order.
    LOOP AT other-columns INTO DATA(column) WHERE hidden = abap_false.
      DATA(slot) = column-slot.
      column-name = |{ alias }/{ column-name }|.
      column-slot = slot_for( name = column-name edm = column-edm length = column-length ).
      column-sql = |p~{ column-slot }|.
      column-unit = COND #( WHEN column-unit IS NOT INITIAL THEN |{ alias }/{ column-unit }| ).
      column-nullable = xsdbool( column-nullable = abap_true OR outer = abap_true ).
      APPEND column TO added.
      APPEND |s~{ slot } AS { column-slot }| TO list.
      IF line_exists( other-order[ slot = slot ] ) AND NOT line_exists( order[ slot = column-slot ] ).
        APPEND VALUE #( slot = column-slot descending = other-order[ slot = slot ]-descending ) TO order.
      ENDIF.
    ENDLOOP.
    DATA on TYPE string_table.
    LOOP AT own INTO slot.
      APPEND |s~{ theirs[ sy-tabix ] } = p~{ slot }| TO on.
    ENDLOOP.
    state-name = add_query( |SELECT { pass( state ) }, { concat_lines_of( table = list sep = `, ` ) } FROM { state-name } AS p |
                         && |{ COND string( WHEN outer = abap_true THEN `LEFT OUTER` ELSE `INNER` ) } JOIN { other-name } AS s |
                         && |ON { concat_lines_of( table = on sep = ` AND ` ) }| ).
    APPEND LINES OF added TO state-columns.
    state-order = order.
    state-aggregated = abap_true.
  ENDMETHOD.


  METHOD join_paths.
    FIND ALL OCCURRENCES OF PCRE `\b[A-Za-z_]\w*(?:/[A-Za-z_]\w*)+(?=\s+with\b)` IN text RESULTS DATA(paths).
    LOOP AT paths INTO DATA(path).
      column( EXPORTING name = substring( val = text off = path-offset len = path-length ) CHANGING state = state ).
    ENDLOOP.
  ENDMETHOD.


  METHOD aggregate_by_steps.
    DATA plain TYPE string_table.
    DATA branches TYPE ty_states.
    DATA aliases TYPE string_table.
    join_paths( EXPORTING text = concat_lines_of( table = items sep = `,` ) CHANGING state = state ).
    flush( CHANGING state = state ).
    LOOP AT items INTO DATA(item).
      FIND PCRE `^(.+?\swith\s+[A-Za-z.]+\s+as\s+([A-Za-z_]\w*))((?:\s+from\s+[A-Za-z_][\w/]*\s+with\s+[A-Za-z.]+)+)$` IN item
        SUBMATCHES DATA(first) DATA(alias) DATA(more).
      IF sy-subrc <> 0.
        APPEND item TO plain.
        CONTINUE.
      ENDIF.
      IF line_exists( aliases[ table_line = alias ] ).
        RAISE EXCEPTION bad( |$apply: { alias } is used twice| ).
      ENDIF.
      APPEND alias TO aliases.
      FIND ALL OCCURRENCES OF PCRE `from\s+([A-Za-z_][\w/]*)\s+with\s+([A-Za-z.]+)` IN more RESULTS DATA(steps).
      DATA(branch) = state.
      DATA(removed) = VALUE string_table( ).
      LOOP AT steps INTO DATA(step).
        DATA(slot) = column( EXPORTING name = substring( val = more off = step-submatches[ 1 ]-offset len = step-submatches[ 1 ]-length )
                             CHANGING state = branch )-slot.
        IF line_exists( branch-partition[ table_line = slot ] ).
          RAISE EXCEPTION bad( |$apply: { item }: from names a property the rows are grouped by already| ).
        ENDIF.
        APPEND slot TO branch-partition.
        APPEND slot TO removed.
      ENDLOOP.
      aggregate( EXPORTING items = first CHANGING state = branch ).
      LOOP AT steps INTO step.
        DELETE branch-partition WHERE table_line = removed[ sy-tabix ].
        aggregate( EXPORTING items = |{ alias } with { substring( val = more off = step-submatches[ 2 ]-offset len = step-submatches[ 2 ]-length ) } as { alias }|
                   CHANGING  state = branch ).
      ENDLOOP.
      APPEND branch TO branches.
    ENDLOOP.
    IF plain IS NOT INITIAL.
      branch = state.
      aggregate( EXPORTING items = concat_lines_of( table = plain sep = `,` ) CHANGING state = branch ).
      INSERT branch INTO branches INDEX 1.
    ENDIF.

    " all of them have one row for each group
    DATA(partition) = state-partition.
    state = branches[ 1 ].
    LOOP AT branches INTO branch FROM 2.
      DATA(list) = VALUE string_table( ( pass( state ) ) ).
      LOOP AT branch-columns INTO DATA(column).
        IF line_exists( partition[ table_line = column-slot ] ).
          CONTINUE.
        ENDIF.
        IF line_exists( state-columns[ name = column-name ] ).
          RAISE EXCEPTION bad( |$apply: { column-name } is used twice| ).
        ENDIF.
        APPEND |s~{ column-slot } AS { column-slot }| TO list.
        APPEND column TO state-columns.
      ENDLOOP.
      DATA(on) = VALUE string_table( ( `s~zz = p~zz` ) ).
      LOOP AT partition INTO slot.
        APPEND |( s~{ slot } = p~{ slot } OR ( s~{ slot } IS NULL AND p~{ slot } IS NULL ) )| TO on.
      ENDLOOP.
      state-name = add_query( |SELECT { concat_lines_of( table = list sep = `, ` ) } FROM { state-name } AS p |
                           && |INNER JOIN { branch-name } AS s ON { concat_lines_of( table = on sep = ` AND ` ) }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD node_of.
    TRY.
        CASE kind.
          WHEN `n`.
            result-n_id = id.
          WHEN `x`.
            result-x_id = to_upper( replace( val = id sub = `-` with = `` occ = 0 ) ).
          WHEN OTHERS.
            result-t_id = id.
        ENDCASE.
      CATCH cx_sy_conversion_error.
        RAISE EXCEPTION bad( |$apply: TopLevels( ): { id } is not a node| ).
    ENDTRY.
  ENDMETHOD.


  METHOD chain.
    IF depth > 5.
      RAISE EXCEPTION bad( `$apply is nested too deeply` ).
    ENDIF.
    DATA(steps) = zcl_acap_url=>split_top( text = text separator = `/` ).
    IF lines( steps ) > 10.
      RAISE EXCEPTION bad( `$apply has more than 10 transformations in a row` ).
    ENDIF.
    LOOP AT steps INTO DATA(item).
      step( EXPORTING text = item depth = depth CHANGING state = state ).
    ENDLOOP.
  ENDMETHOD.


  METHOD step.
    DATA(trimmed) = condense( text ).
    IF trimmed = `identity`.
      RETURN.
    ENDIF.
    DATA(open) = find( val = trimmed sub = `(` ).
    IF open < 1 OR substring( val = trimmed off = strlen( trimmed ) - 1 len = 1 ) <> `)`.
      RAISE EXCEPTION bad( |$apply: { trimmed } is not a transformation| ).
    ENDIF.
    DATA(name) = condense( substring( val = trimmed len = open ) ).
    DATA(args) = condense( substring( val = trimmed off = open + 1 len = strlen( trimmed ) - open - 2 ) ).
    IF args IS INITIAL.
      RAISE EXCEPTION bad( |$apply: { name }( ) is empty| ).
    ENDIF.

    " these keep every row, or say themselves what becomes of the tree
    IF name <> `compute` AND name <> `orderby` AND name <> `expand` AND name <> `ancestors` AND name <> `descendants`
        AND name <> `traverse` AND name <> sap_top_levels.
      state-closed = abap_false.
    ENDIF.

    CASE name.
      WHEN `ancestors` OR `descendants`.
        relatives( EXPORTING name = name args = args depth = depth CHANGING state = state ).
      WHEN `traverse`.
        traverse( EXPORTING args = args CHANGING state = state ).
      WHEN sap_top_levels.
        top_levels( EXPORTING args = args CHANGING state = state ).
      WHEN `filter`.
        add_filter( EXPORTING text = args CHANGING state = state ).
      WHEN `search`.
        add_search( EXPORTING text = args CHANGING state = state ).
      WHEN `compute`.
        add_compute( EXPORTING text = args CHANGING state = state ).
      WHEN `aggregate`.
        aggregate( EXPORTING items = args CHANGING state = state ).
      WHEN `groupby`.
        group_by( EXPORTING args = args depth = depth CHANGING state = state ).
      WHEN `topcount` OR `bottomcount` OR `topsum` OR `bottomsum` OR `toppercent` OR `bottompercent`.
        top_of( EXPORTING name = name args = args CHANGING state = state ).
      WHEN `orderby`.
        order_of( EXPORTING items = zcl_acap_url=>split_top( text = args separator = `,` ) CHANGING state = state ).
      WHEN `top` OR `skip`.
        IF NOT matches( val = args pcre = `[0-9]{1,9}` ).
          RAISE EXCEPTION bad( |$apply: { name }( ) takes a whole number| ).
        ENDIF.
        limit( EXPORTING rows = CONV #( args ) after = xsdbool( name = `skip` ) CHANGING state = state ).
      WHEN `concat`.
        DATA(sequences) = zcl_acap_url=>split_top( text = args separator = `,` ).
        IF lines( sequences ) < 2 OR lines( sequences ) > 10.
          RAISE EXCEPTION bad( `$apply: concat( ) takes 2 to 10 sequences of transformations` ).
        ENDIF.
        DATA branches TYPE ty_states.
        LOOP AT sequences INTO DATA(sequence).
          DATA(branch) = state.
          chain( EXPORTING text = sequence depth = depth + 1 CHANGING state = branch ).
          flush( CHANGING state = branch ).
          APPEND branch TO branches.
        ENDLOOP.
        state = union( branches ).
      WHEN `expand`.
        DATA(expanded) = add_expand( args ).
        state-expand = COND #( WHEN state-expand IS INITIAL THEN expanded ELSE |{ state-expand },{ expanded }| ).
      WHEN `join` OR `outerjoin`.
        join_related( EXPORTING args = args outer = xsdbool( name = `outerjoin` ) depth = depth CHANGING state = state ).
      WHEN `nest` OR `addnested`.
        " known gap: lists inside the rows of the one statement
        RAISE EXCEPTION unsupported( |$apply: { name }( ) is not implemented| ).
      WHEN OTHERS.
        RAISE EXCEPTION bad( |$apply: unknown transformation { name }| ).
    ENDCASE.
  ENDMETHOD.


  METHOD add_filter.
    IF state-base = abap_true.
      APPEND text TO state-filters.
      RETURN.
    ENDIF.
    values = zcl_acap_filter=>parse( text = rewrite( state = state text = text ) entity = as_entity( state ) after = values ).
    access->check_targets( service = service targets = values-targets ).
    state-name = add_query( |SELECT { pass( state ) } FROM { state-name } AS p WHERE { values-where }| ).
  ENDMETHOD.


  METHOD add_search.
    IF state-base = abap_true.
      CLEAR values-where.
      values = zcl_acap_search=>add( entity = entity service = service search = text filter = values ).
      APPEND values-where TO state-restrictions.
      RETURN.
    ENDIF.
    " in what is left of the searched properties, else in every text of the result
    DATA(rows) = as_entity( state ).
    LOOP AT entity-fields INTO DATA(digits) WHERE type_kind = cl_abap_typedescr=>typekind_num.
      DELETE rows-fields WHERE prop = digits-prop.
    ENDLOOP.
    LOOP AT zcl_acap_search=>fields_of( entity ) INTO DATA(searched).
      READ TABLE state-columns INTO DATA(column) WITH KEY name = entity-fields[ name = searched ]-prop hidden = abap_false.
      IF sy-subrc = 0.
        rows-fields[ name = column-slot ]-searchable = abap_true.
      ENDIF.
    ENDLOOP.
    state-name = add_query( |SELECT { pass( state ) } FROM { state-name } AS p |
                         && |WHERE { zcl_acap_search=>search_where( entity = rows search = text ) }| ).
  ENDMETHOD.


  METHOD compute_items.
    " in the first query a path or a count becomes a column of the entity
    DATA targets TYPE string_table.
    IF state-base = abap_true.
      DATA(reached) = zcl_acap_reach=>extend( EXPORTING text = text service = service
                                              CHANGING  entity = entity targets = targets ).
      access->check_targets( service = service targets = targets ).
      result = zcl_acap_filter=>compute( text = reached entity = entity ).
    ELSE.
      result = zcl_acap_filter=>compute( text = rewrite( state = state text = text ) entity = as_entity( state ) ).
    ENDIF.
  ENDMETHOD.


  METHOD add_compute.
    " a second compute may name what the first one made
    IF state-base = abap_true AND state-computed IS NOT INITIAL.
      flush( CHANGING state = state ).
    ENDIF.
    DATA(computed) = compute_items( state = state text = text ).
    DATA added TYPE ty_columns.
    LOOP AT computed INTO DATA(item).
      IF line_exists( state-columns[ name = item-name ] ).
        RAISE EXCEPTION bad( |$compute: { item-name } is already a property| ).
      ENDIF.
      DATA(length) = COND i( WHEN item-edm = `Edm.String` THEN 128 ELSE 0 ).
      DATA(new_column) = VALUE ty_column( name     = item-name
                                          slot     = slot_for( name = item-name edm = item-edm length = length )
                                          sql      = item-sql
                                          edm      = item-edm
                                          length   = length
                                          decimals = -1
                                          nullable = abap_true ).
      APPEND new_column TO added.
      IF state-base = abap_true.
        APPEND new_column TO state-columns.
        item-column = new_column-slot.
        APPEND item TO state-computed.
      ENDIF.
    ENDLOOP.
    IF state-base = abap_false.
      extend( EXPORTING added = added CHANGING state = state ).
    ENDIF.
  ENDMETHOD.


  METHOD add_expand.
    DATA(parts) = zcl_acap_url=>split_top( text = args separator = `,` ).
    DATA(nav) = condense( parts[ 1 ] ).
    DATA(options) = ``.
    LOOP AT parts INTO DATA(part) FROM 2.
      part = condense( part ).
      DATA(option) = ``.
      IF part CP `filter(*)`.
        option = `$filter=` && substring( val = part off = 7 len = strlen( part ) - 8 ).
      ELSEIF part CP `expand(*)`.
        option = `$expand=` && add_expand( substring( val = part off = 7 len = strlen( part ) - 8 ) ).
      ELSE.
        RAISE EXCEPTION bad( |$apply: expand( ) takes a navigation property, filter( ) and expand( )| ).
      ENDIF.
      options = options && COND string( WHEN options IS NOT INITIAL THEN `;` ) && option.
    ENDLOOP.
    result = nav && COND string( WHEN options IS NOT INITIAL THEN |({ options })| ).
  ENDMETHOD.


  METHOD group_by.
    DATA(parts) = zcl_acap_url=>split_top( text = args separator = `,` ).
    DATA(list) = condense( parts[ 1 ] ).
    IF strlen( list ) < 3 OR substring( val = list len = 1 ) <> `(`
        OR substring( val = list off = strlen( list ) - 1 len = 1 ) <> `)`.
      RAISE EXCEPTION bad( `$apply: groupby((a,b),...) names the properties in parentheses` ).
    ENDIF.
    list = substring( val = list off = 1 len = strlen( list ) - 2 ).
    IF lines( parts ) > 2.
      RAISE EXCEPTION bad( `$apply: groupby( ) takes the properties and one sequence of transformations` ).
    ENDIF.
    DATA(inner) = COND string( WHEN lines( parts ) = 2 THEN condense( parts[ 2 ] ) ).

    " the groupings: one, or with rollup( ) one per level
    DATA plain TYPE string_table.
    TYPES: BEGIN OF ty_rollup,
             names    TYPE string_table,
             with_all TYPE abap_bool,
           END OF ty_rollup.
    DATA rollups TYPE STANDARD TABLE OF ty_rollup WITH EMPTY KEY.
    LOOP AT zcl_acap_url=>split_top( text = list separator = `,` ) INTO DATA(item).
      item = condense( item ).
      IF item CP `rollup(*)`.
        DATA(rollup) = VALUE string_table( ).
        DATA(with_all) = abap_false.
        LOOP AT zcl_acap_url=>split_top( text = substring( val = item off = 7 len = strlen( item ) - 8 ) separator = `,` ) INTO DATA(level).
          level = condense( level ).
          IF level = `$all`.
            with_all = abap_true.
          ELSE.
            APPEND level TO rollup.
          ENDIF.
        ENDLOOP.
        IF rollup IS INITIAL.
          RAISE EXCEPTION bad( `$apply: rollup( ) needs properties` ).
        ENDIF.
        APPEND VALUE #( names = rollup with_all = with_all ) TO rollups.
      ELSE.
        APPEND item TO plain.
      ENDIF.
    ENDLOOP.
    " with several rollup( ) every level of one goes with every level of the others
    TYPES ty_levels TYPE STANDARD TABLE OF string_table WITH EMPTY KEY.
    DATA(levels) = VALUE ty_levels( ( plain ) ).
    LOOP AT rollups INTO DATA(one_rollup).
      DATA(combined) = VALUE ty_levels( ).
      LOOP AT levels INTO DATA(dimensions).
        DATA(depth_of) = lines( one_rollup-names ).
        WHILE depth_of >= COND i( WHEN one_rollup-with_all = abap_true THEN 0 ELSE 1 ).
          DATA(longer) = dimensions.
          LOOP AT one_rollup-names INTO level TO depth_of.
            IF NOT line_exists( longer[ table_line = level ] ).
              APPEND level TO longer.
            ENDIF.
          ENDLOOP.
          APPEND longer TO combined.
          depth_of = depth_of - 1.
        ENDWHILE.
      ENDLOOP.
      levels = combined.
      IF lines( levels ) > 30.
        RAISE EXCEPTION bad( `$apply: the rollup( ) of a groupby( ) make more than 30 levels together` ).
      ENDIF.
    ENDLOOP.

    " paths named later are joined now, while the rows still come from the table
    LOOP AT levels INTO dimensions.
      LOOP AT dimensions INTO item.
        column( EXPORTING name = item CHANGING state = state ).
      ENDLOOP.
    ENDLOOP.
    join_paths( EXPORTING text = inner CHANGING state = state ).
    flush( CHANGING state = state ).

    " each level is the sequence with its dimensions added to the partition
    DATA branches TYPE ty_states.
    LOOP AT levels INTO dimensions.
      DATA(branch) = state.
      DATA(grouping) = VALUE ty_columns( ).
      DATA(order) = VALUE ty_sorts( ).
      LOOP AT dimensions INTO item.
        DATA(dimension) = column( EXPORTING name = item CHANGING state = branch ).
        dimension-hidden = abap_false.
        dimension-sql = |p~{ dimension-slot }|.
        APPEND dimension TO grouping.
        APPEND VALUE #( slot = dimension-slot ) TO order.
        IF NOT line_exists( branch-partition[ table_line = dimension-slot ] ).
          APPEND dimension-slot TO branch-partition.
        ENDIF.
      ENDLOOP.
      IF inner IS INITIAL.
        aggregate( EXPORTING items = `` CHANGING state = branch ).
      ELSE.
        chain( EXPORTING text = inner depth = depth + 1 CHANGING state = branch ).
        flush( CHANGING state = branch ).
      ENDIF.

      " the dimensions lead every kind of row, and the order
      DATA(shapes) = shapes_of( branch ).
      LOOP AT shapes ASSIGNING FIELD-SYMBOL(<shape>).
        LOOP AT grouping INTO dimension.
          DATA(position) = sy-tabix.
          DELETE <shape> WHERE name = dimension-name.
          INSERT dimension INTO <shape> INDEX position.
        ENDLOOP.
      ENDLOOP.
      branch-shapes = shapes.
      LOOP AT grouping INTO dimension.
        branch-columns[ slot = dimension-slot ]-hidden = abap_false.
      ENDLOOP.
      LOOP AT branch-order INTO DATA(sort).
        IF NOT line_exists( order[ slot = sort-slot ] ).
          APPEND sort TO order.
        ENDIF.
      ENDLOOP.
      branch-order = order.
      branch-partition = state-partition.
      branch-aggregated = abap_true.
      APPEND branch TO branches.
    ENDLOOP.
    IF lines( branches ) = 1.
      state = branches[ 1 ].
    ELSE.
      state = union( branches ).
    ENDIF.
  ENDMETHOD.


  METHOD aggregate.
    DATA calls TYPE STANDARD TABLE OF ty_aggregate WITH EMPTY KEY.
    DATA columns TYPE string_table.
    DATA group TYPE string_table.
    DATA shape TYPE ty_columns.
    DATA order TYPE ty_sorts.

    IF items IS NOT INITIAL.
      DATA(all_items) = VALUE string_table( FOR part IN zcl_acap_url=>split_top( text = items separator = `,` ) ( condense( part ) ) ).
      LOOP AT all_items TRANSPORTING NO FIELDS WHERE table_line CS ` from `.
        IF matches( val = all_items[ sy-tabix ] pcre = `.+?\swith\s+[A-Za-z.]+\s+as\s+\w+(\s+from\s+[A-Za-z_][\w/]*\s+with\s+[A-Za-z.]+)+` ).
          aggregate_by_steps( EXPORTING items = all_items CHANGING state = state ).
          RETURN.
        ENDIF.
      ENDLOOP.
      LOOP AT all_items INTO DATA(item).
        DATA(alias) = ``.
        DATA(method) = ``.
        DATA(operand) = ``.
        DATA(custom) = abap_false.
        IF matches( val = item pcre = `\$count\s+as\s+[A-Za-z_]\w*` ).
          method = `$count`.
          alias = match( val = item pcre = `\w+$` ).
        ELSEIF matches( val = item pcre = `[A-Za-z_]\w*(\s+as\s+[A-Za-z_]\w*)?` ).
          " a custom aggregate: the declaration says how
          custom = abap_true.
          operand = match( val = item pcre = `^\w+` ).
          alias = match( val = item pcre = `\w+$` ).
          method = VALUE #( entity-fields[ prop = operand ]-aggregate OPTIONAL ).
          IF method IS INITIAL.
            RAISE EXCEPTION bad( |$apply: { operand } has no @Aggregation.default: write aggregate( expression with method as name )| ).
          ENDIF.
          IF state-aggregated = abap_true AND ( method = `average` OR method = `countdistinct` ).
            RAISE EXCEPTION bad( |$apply: { operand } is aggregated with { method }, which is not possible on rows that are aggregated already| ).
          ENDIF.
        ELSE.
          IF matches( val = item pcre = `.*/\$count(\(.*\))?\s+as\s+\w+` ).
            " Items/$count as n: the related entities of all rows together
            item = replace( val = item pcre = `\s+as\s+(\w+)$` with = ` with sum as $1` ).
          ENDIF.
          FIND PCRE `^(.+?)\s+with\s+([A-Za-z.]+)\s+as\s+([A-Za-z_]\w*)$` IN item SUBMATCHES operand method alias.
          IF sy-subrc <> 0.
            RAISE EXCEPTION bad( |$apply: write aggregate( expression with method as name ), not { item }| ).
          ENDIF.
        ENDIF.
        IF line_exists( calls[ alias = alias ] ).
          RAISE EXCEPTION bad( |$apply: { alias } is used twice| ).
        ENDIF.
        APPEND VALUE #( method = method operand = operand alias = alias custom = custom ) TO calls.
      ENDLOOP.
    ENDIF.

    " operands first: on the table a path or an expression still joins the first query
    LOOP AT calls ASSIGNING FIELD-SYMBOL(<call>) WHERE method <> `$count`.
      <call>-of = term( EXPORTING text = <call>-operand CHANGING state = state ).
      IF <call>-of-unit IS NOT INITIAL AND <call>-method <> `countdistinct`.
        IF state-aggregated = abap_true AND NOT line_exists( state-columns[ name = <call>-of-unit ] ).
          RAISE EXCEPTION bad( |$apply: { <call>-operand } can only be aggregated again together with { <call>-of-unit }| ).
        ENDIF.
        <call>-unit = column( EXPORTING name = <call>-of-unit CHANGING state = state ).
      ENDIF.
    ENDLOOP.
    flush( CHANGING state = state ).

    LOOP AT state-partition INTO DATA(slot).
      DATA(by) = state-columns[ slot = slot ].
      by-hidden = abap_false.
      APPEND |p~{ slot } AS { slot }| TO columns.
      APPEND |p~{ slot }| TO group.
      APPEND by TO shape.
      APPEND VALUE #( slot = slot ) TO order.
    ENDLOOP.

    LOOP AT calls INTO DATA(item_call).
        DATA(method_name) = item_call-method.
        DATA(edm) = `Edm.Int64`.
        DATA(length) = 0.
        DATA(decimals) = 0.
        DATA(call) = `COUNT( * )`.
        IF method_name <> `$count`.
          DATA(of) = item_call-of.
          DATA(value) = |p~{ of-slot }|.
          DATA(integer) = xsdbool( of-edm = `Edm.Byte` OR of-edm = `Edm.Int16` OR of-edm = `Edm.Int32` OR of-edm = `Edm.Int64` ).
          DATA(float) = xsdbool( of-edm = `Edm.Double` OR of-edm = `Edm.Single` ).
          DATA(numeric) = xsdbool( integer = abap_true OR float = abap_true OR of-edm = `Edm.Decimal` ).
          CASE method_name.
            WHEN `sum` OR `average`.
              IF numeric = abap_false.
                RAISE EXCEPTION bad( |$apply: { method_name } needs a number, { item_call-operand } is { of-edm }| ).
              ENDIF.
              IF float = abap_true.
                edm = `Edm.Double`.
                call = COND #( WHEN method_name = `sum` THEN |SUM( { value } )| ELSE |AVG( { value } )| ).
              ELSEIF method_name = `average`.
                edm = `Edm.Decimal`.
                decimals = -1.
                call = |cast( AVG( { value } AS DEC( 31, 6 ) ) AS dec( 31, 6 ) )|.
              ELSEIF integer = abap_true.
                call = |cast( SUM( { value } ) as dec( 31, 0 ) )|.
              ELSE.
                edm = `Edm.Decimal`.
                decimals = -1.
                call = |cast( SUM( { value } ) as dec( 31, 6 ) )|.
              ENDIF.
            WHEN `min` OR `max`.
              IF of-edm = `Edm.Boolean` OR of-edm = `Edm.Guid`.
                RAISE EXCEPTION bad( |$apply: { method_name } of { of-edm } is not possible| ).
              ENDIF.
              edm = of-edm.
              length = of-length.
              decimals = of-decimals.
              call = |{ to_upper( method_name ) }( { value } )|.
            WHEN `countdistinct`.
              call = |COUNT( DISTINCT { value } )|.
            WHEN OTHERS.
              IF item_call-custom = abap_false.
                RAISE EXCEPTION bad( |$apply: unknown aggregation method { method_name }| ).
              ENDIF.
              " a currency or unit: the one that all rows have
              edm = of-edm.
              length = of-length.
              call = |case when MIN( { value } ) = MAX( { value } ) then MIN( { value } ) end|.
          ENDCASE.
          IF item_call-custom = abap_true AND integer = abap_true.
            " the result has the name of the property: a sum has its type. Clients take a small integer as a JSON
            " number, which Decimal and Int64 are not with IEEE754Compatible=true
            DATA(small) = xsdbool( of-edm <> `Edm.Int64` ).
            CASE method_name.
              WHEN `sum`.
                edm = of-edm.
              WHEN `average`.
                IF small = abap_true.
                  edm = `Edm.Double`.
                  call = |cast( { call } AS fltp )|.
                ENDIF.
              WHEN `countdistinct`.
                edm = COND #( WHEN small = abap_true THEN `Edm.Int32` ELSE `Edm.Int64` ).
            ENDCASE.
          ENDIF.
          " as in CAP: amounts in different currencies have no total
          IF item_call-unit IS NOT INITIAL.
            call = |case when MIN( p~{ item_call-unit-slot } ) = MAX( p~{ item_call-unit-slot } ) then { call } end|.
          ENDIF.
        ENDIF.
        DATA(new_column) = VALUE ty_column( name     = item_call-alias
                                            slot     = slot_for( name = item_call-alias edm = edm length = length )
                                            edm      = edm
                                            length   = length
                                            decimals = decimals
                                            unit     = item_call-unit-name
                                            " without any value there is no smallest, no average and no sum
                                            nullable = xsdbool( method_name <> `$count` AND method_name <> `countdistinct` ) ).
        new_column-sql = |p~{ new_column-slot }|.
        APPEND |{ call } AS { new_column-slot }| TO columns.
        APPEND new_column TO shape.
    ENDLOOP.
    IF columns IS INITIAL.
      RAISE EXCEPTION bad( `$apply: nothing to group by and nothing to aggregate` ).
    ENDIF.

    APPEND `1 AS zz` TO columns.
    APPEND `1 AS xset` TO columns.
    DATA(body) = |SELECT { concat_lines_of( table = columns sep = `, ` ) } FROM { state-name } AS p|.
    IF group IS NOT INITIAL.
      body = body && | GROUP BY { concat_lines_of( table = group sep = `, ` ) }|.
    ENDIF.
    state-name = add_query( body ).
    state-columns = shape.
    state-order = order.
    state-aggregated = abap_true.
    CLEAR state-shapes.
  ENDMETHOD.


  METHOD top_of.
    DATA(parts) = zcl_acap_url=>split_top( text = args separator = `,` ).
    IF lines( parts ) <> 2 OR NOT matches( val = condense( parts[ 1 ] ) pcre = `[0-9]{1,9}(\.[0-9]{1,6})?` ).
      RAISE EXCEPTION bad( |$apply: write { name }(number,expression)| ).
    ENDIF.
    DATA(amount) = condense( parts[ 1 ] ).
    DATA(descending) = xsdbool( find( val = name sub = `top` ) = 0 ).
    order_of( EXPORTING items = VALUE #( ( condense( parts[ 2 ] ) && COND string( WHEN descending = abap_true THEN ` desc` ) ) )
              CHANGING  state = state ).
    IF name CP `*count`.
      limit( EXPORTING rows = CONV #( amount ) CHANGING state = state ).
      RETURN.
    ENDIF.

    " topsum, toppercent: the rows in order until the sum before a row reaches the limit
    DATA(slot) = state-order[ 1 ]-slot.
    flush( CHANGING state = state ).
    DATA(measure) = state-columns[ slot = slot ].
    DATA(kind) = category( edm = measure-edm length = measure-length ).
    IF kind <> `n` AND kind <> `f`.
      RAISE EXCEPTION bad( |$apply: { name } needs a number| ).
    ENDIF.
    " the database limits a calculation to 31 places, so each side gets only the places it needs
    DATA(percent) = xsdbool( name CP `*percent` ).
    DATA(type) = COND string( WHEN percent = abap_true THEN `dec( 19, 4 )` ELSE `dec( 23, 6 )` ).
    DATA(share) = COND string( WHEN percent = abap_true THEN `dec( 7, 6 )` ELSE `dec( 23, 6 )` ).
    IF percent = abap_true.
      " as a fraction of one, 100 at most
      DATA fraction TYPE p LENGTH 8 DECIMALS 6.
      fraction = nmin( val1 = CONV decfloat34( amount ) val2 = 100 ) / 100.
      amount = |{ fraction }|.
    ENDIF.
    DATA(value) = |cast( p~{ slot } as { type } )|.
    DATA(within) = COND string( WHEN state-partition IS NOT INITIAL
                                THEN |partition by { concat_lines_of( table = state-partition sep = `, ` ) } | ).
    DATA(summed) = add_query( |SELECT { pass( state ) }, { value } AS zv, SUM( { value } ) over( { window( state = state order = state-order ) } ) AS zc, |
                           && |SUM( { value } ) over( { within }) AS zt FROM { state-name } AS p| ).
    DATA(sized) = add_query( |SELECT { pass( state ) }, p~zv AS zv, cast( p~zc as { type } ) AS zc, cast( p~zt as { type } ) AS zt, |
                          && |cast( { cl_abap_dyn_prg=>quote( amount ) } as { share } ) AS zl FROM { summed } AS p| ).
    DATA(condition) = COND string( WHEN percent = abap_true
                                   THEN |( p~zc - p~zv ) - p~zt * p~zl < 0|
                                   ELSE |( p~zc - p~zv ) - ( p~zl ) < 0| ).
    state-name = add_query( |SELECT { pass( state ) } FROM { sized } AS p WHERE { condition }| ).
  ENDMETHOD.


  METHOD limit.
    flush( CHANGING state = state ).
    DATA(numbered) = add_query( |SELECT { pass( state ) }, row_number( ) over( { window( state = state order = state-order ) } ) AS zn |
                             && |FROM { state-name } AS p| ).
    state-name = add_query( |SELECT { pass( state ) } FROM { numbered } AS p WHERE p~zn { COND string( WHEN after = abap_true THEN `>` ELSE `<=` ) } { rows }| ).
  ENDMETHOD.


  METHOD union.
    DATA numbered TYPE string_table.
    DATA empty TYPE string_table.
    DATA selects TYPE string_table.

    result-partition = branches[ 1 ]-partition.
    " the columns of all branches; a slot is the same property and type everywhere
    LOOP AT branches INTO DATA(branch).
      LOOP AT branch-columns INTO DATA(column) WHERE name <> `$zp`.
        column-sql = |p~{ column-slot }|.
        IF NOT line_exists( result-columns[ slot = column-slot ] ).
          APPEND column TO result-columns.
        ELSE.
          ASSIGN result-columns[ slot = column-slot ] TO FIELD-SYMBOL(<merged>).
          <merged>-hidden = xsdbool( <merged>-hidden = abap_true AND column-hidden = abap_true ).
          <merged>-nullable = xsdbool( <merged>-nullable = abap_true OR column-nullable = abap_true ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    " per branch: its position in its own order, and an empty copy that lends typed NULLs to the others
    LOOP AT branches INTO branch.
      " a concat( ) inside has a position already, which only orders this one
      DATA(plain) = branch.
      DELETE plain-columns WHERE name = `$zp`.
      DATA(name) = add_query( |SELECT { pass( plain ) }, row_number( ) over( { window( state = branch order = branch-order ) } ) AS zp |
                           && |FROM { branch-name } AS p| ).
      APPEND name TO numbered.
    ENDLOOP.

    LOOP AT branches INTO branch.
      DATA(index) = sy-tabix.
      DATA(list) = VALUE string_table( ).
      DATA(joins) = VALUE string_table( ).
      LOOP AT result-columns INTO column.
        DATA(source) = |b~{ column-slot }|.
        IF NOT line_exists( branch-columns[ slot = column-slot ] ).
          LOOP AT branches INTO DATA(donor).
            IF line_exists( donor-columns[ slot = column-slot ] ).
              DATA(at) = sy-tabix.
              EXIT.
            ENDIF.
          ENDLOOP.
          source = |z{ at }~{ column-slot }|.
          IF NOT line_exists( empty[ table_line = |{ at }| ] ).
            APPEND |{ at }| TO empty.
            APPEND |{ at }| TO empty.
            empty[ lines( empty ) ] = add_query( |SELECT { pass( donor ) } FROM { donor-name } AS p WHERE p~zz = 0| ).
          ENDIF.
          DATA(join) = | LEFT OUTER JOIN { empty[ line_index( empty[ table_line = |{ at }| ] ) + 1 ] } AS z{ at } ON z{ at }~zz = b~zz|.
          IF NOT line_exists( joins[ table_line = join ] ).
            APPEND join TO joins.
          ENDIF.
        ENDIF.
        " one type per column, whatever each branch made of it. Text only when the branches can differ
        " (computed, or of another length): the database refuses to cast a NUMC column here
        DATA(texts_differ) = abap_false.
        LOOP AT branches INTO DATA(holder).
          READ TABLE holder-columns INTO DATA(held) WITH KEY slot = column-slot.
          IF sy-subrc = 0 AND ( held-length = 128 OR held-length <> column-length ).
            texts_differ = abap_true.
          ENDIF.
        ENDLOOP.
        source = SWITCH #( substring( val = column-slot len = 1 )
                   WHEN `n` THEN |cast( { source } as dec( 31, 6 ) )|
                   WHEN `f` THEN |cast( { source } as fltp )|
                   WHEN `t` THEN COND #( WHEN texts_differ = abap_true THEN |cast( { source } as char( 128 ) )| ELSE source )
                   ELSE source ).
        APPEND |{ source } AS { column-slot }| TO list.
      ENDLOOP.
      APPEND `1 AS zz` TO list.
      APPEND |b~xset + { lines( result-shapes ) } AS xset| TO list.
      APPEND `b~zp AS zp` TO list.
      APPEND |SELECT { concat_lines_of( table = list sep = `, ` ) } FROM { numbered[ index ] } AS b{ concat_lines_of( table = joins ) }| TO selects.
      APPEND LINES OF shapes_of( branch ) TO result-shapes.
      result-aggregated = xsdbool( result-aggregated = abap_true OR branch-aggregated = abap_true ).
      IF result-expand IS INITIAL.
        result-expand = branch-expand.
      ENDIF.
    ENDLOOP.
    result-name = add_query( concat_lines_of( table = selects sep = ` UNION ALL ` ) ).
    APPEND VALUE #( name = `$zp` slot = `zp` sql = `p~zp` hidden = abap_true ) TO result-columns.
    result-order = VALUE #( ( slot = `xset` ) ( slot = `zp` ) ).
  ENDMETHOD.


  METHOD shapes_of.
    result = state-shapes.
    IF result IS INITIAL.
      DATA shape TYPE ty_columns.
      LOOP AT state-columns INTO DATA(column) WHERE hidden = abap_false.
        APPEND column TO shape.
      ENDLOOP.
      APPEND shape TO result.
    ENDIF.
  ENDMETHOD.


  METHOD column.
    DATA(wanted) = condense( name ).
    READ TABLE state-columns INTO result WITH KEY name = wanted.
    IF sy-subrc = 0.
      RETURN.
    ENDIF.
    IF state-base = abap_false OR find( val = wanted sub = `/` ) < 0.
      RAISE EXCEPTION bad( |$apply: there is no property { wanted } here| ).
    ENDIF.
    SPLIT wanted AT `/` INTO TABLE DATA(steps).
    DATA(current) = entity.
    DATA(alias) = `p`.
    DATA(path) = ``.
    LOOP AT steps INTO DATA(segment) TO lines( steps ) - 1.
      READ TABLE current-associations INTO DATA(association) WITH KEY name = segment.
      IF sy-subrc <> 0.
        IF line_exists( current-collections[ name = segment ] ).
          RAISE EXCEPTION bad( |$apply: { wanted } goes through a collection: write join({ segment } as X)/ first, then X/{ steps[ lines( steps ) ] }| ).
        ENDIF.
        RAISE EXCEPTION bad( |$apply: { current-name } has no navigation property { segment }| ).
      ENDIF.
      current = service-entities[ name = association-target ].
      access->check( entity = current activity = zcl_acap_access=>activity-read ).
      access->check_targets( service = service targets = VALUE #( ( current-name ) ) ).
      path = path && segment && `/`.
      READ TABLE state-joins INTO DATA(join) WITH KEY path = path.
      IF sy-subrc <> 0.
        join = VALUE #( path = path alias = |o{ lines( state-joins ) + 1 }| ).
        join-text = | LEFT OUTER JOIN { zcl_acap_source=>from( current ) } AS { join-alias } ON |.
        LOOP AT association-links INTO DATA(link).
          join-text = join-text && COND string( WHEN sy-tabix > 1 THEN ` AND ` )
                   && |{ join-alias }~{ link-child_field } = { alias }~{ link-parent_field }|.
        ENDLOOP.
        APPEND join TO state-joins.
      ENDIF.
      alias = join-alias.
    ENDLOOP.
    DATA(property) = steps[ lines( steps ) ].
    READ TABLE current-fields INTO DATA(field) WITH KEY prop = property.
    IF sy-subrc <> 0 OR field-virtual = abap_true OR category( edm = field-edm length = field-length ) IS INITIAL.
      RAISE EXCEPTION bad( |$apply: { current-name } has no usable property { property }| ).
    ENDIF.
    " joined for this request only: not part of an entity row unless grouped by
    result = VALUE #( name     = wanted
                      slot     = slot_for( name = wanted edm = field-edm length = field-length )
                      sql      = |{ alias }~{ field-name }|
                      edm      = field-edm
                      length   = field-length
                      decimals = field-decimals
                      hidden   = abap_true
                      nullable = abap_true ).
    IF field-unit IS NOT INITIAL.
      result-unit = path && field-unit.
    ENDIF.
    APPEND result TO state-columns.
    IF result-unit IS NOT INITIAL.
      " joined together with the amount: later it cannot be reached any more
      column( EXPORTING name = result-unit CHANGING state = state ).
    ENDIF.
  ENDMETHOD.


  METHOD term.
    DATA(wanted) = condense( text ).
    IF line_exists( state-columns[ name = wanted ] ) OR matches( val = wanted pcre = `[A-Za-z_]\w*(/[A-Za-z_]\w*)*` ).
      result = column( EXPORTING name = wanted CHANGING state = state ).
      RETURN.
    ENDIF.
    hidden_count = hidden_count + 1.
    DATA(alias) = |zzterm{ hidden_count }|.
    DATA(computed) = compute_items( state = state text = |{ wanted } as { alias }| ).
    DATA(item) = computed[ 1 ].
    result = VALUE #( name   = alias
                      slot   = slot_for( name = alias edm = item-edm length = 128 )
                      sql    = item-sql
                      edm    = item-edm
                      length = 128
                      hidden = abap_true ).
    IF state-base = abap_true.
      APPEND result TO state-columns.
    ELSE.
      extend( EXPORTING added = VALUE #( ( result ) ) CHANGING state = state ).
      result-sql = |p~{ result-slot }|.
    ENDIF.
  ENDMETHOD.


  METHOD sql.
    " with joins, every column of the entity says so
    result = COND #( WHEN state-base = abap_true AND state-joins IS NOT INITIAL
                     THEN zcl_acap_query=>qualify( entity = entity text = text )
                     ELSE text ).
  ENDMETHOD.


  METHOD as_entity.
    result-name = entity-name.
    LOOP AT state-columns INTO DATA(column) WHERE hidden = abap_false.
      APPEND VALUE #( name      = column-slot
                      prop      = replace( val = column-name sub = `/` with = `__` occ = 0 )
                      edm       = column-edm
                      length    = column-length
                      decimals  = column-decimals
                      " the filter then counts a missing value as different from every value
                      path      = COND #( WHEN column-nullable = abap_true THEN column-name )
                      type_kind = SWITCH #( column-edm
                                            WHEN `Edm.String` OR `Edm.Boolean` THEN cl_abap_typedescr=>typekind_char ) )
        TO result-fields.
    ENDLOOP.
  ENDMETHOD.


  METHOD rewrite.
    " every other piece between quotes is a value
    SPLIT text AT `'` INTO TABLE DATA(pieces).
    LOOP AT pieces ASSIGNING FIELD-SYMBOL(<piece>).
      IF sy-tabix MOD 2 = 0.
        CONTINUE.
      ENDIF.
      LOOP AT state-columns INTO DATA(column).
        IF find( val = column-name sub = `/` ) > 0.
          <piece> = replace( val = <piece> sub = column-name with = replace( val = column-name sub = `/` with = `__` occ = 0 ) occ = 0 ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
    result = concat_lines_of( table = pieces sep = `'` ).
    IF text CP `*'`.
      " SPLIT leaves out the empty piece behind the last quote
      result = result && `'`.
    ENDIF.
  ENDMETHOD.


  METHOD default_order.
    LOOP AT entity-keys INTO DATA(key).
      DATA(prop) = entity-fields[ name = key ]-prop.
      IF line_exists( state-columns[ name = prop ] ).
        APPEND VALUE #( slot = state-columns[ name = prop ]-slot ) TO result.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD order_of.
    DATA order TYPE ty_sorts.
    LOOP AT items INTO DATA(item).
      item = condense( item ).
      DATA(descending) = abap_false.
      IF matches( val = item pcre = `.+\s(asc|desc)` ).
        descending = xsdbool( item CP `* desc` ).
        item = replace( val = item pcre = `\s+(asc|desc)$` with = `` ).
      ENDIF.
      DATA(by) = term( EXPORTING text = item CHANGING state = state ).
      APPEND VALUE #( slot = by-slot descending = descending ) TO order.
    ENDLOOP.
    DATA(before) = COND ty_sorts( WHEN state-order IS INITIAL AND state-base = abap_true THEN default_order( state ) ELSE state-order ).
    LOOP AT before INTO DATA(sort).
      IF NOT line_exists( order[ slot = sort-slot ] ).
        APPEND sort TO order.
      ENDIF.
    ENDLOOP.
    state-order = order.
  ENDMETHOD.


  METHOD flush.
    IF state-base = abap_false.
      RETURN.
    ENDIF.
    DATA(text) = ``.
    LOOP AT state-filters INTO DATA(one).
      text = text && COND string( WHEN text IS NOT INITIAL THEN ` and ` ) && |({ one })|.
    ENDLOOP.
    DATA(where) = ``.
    IF text IS NOT INITIAL.
      values = zcl_acap_reach=>filter( EXPORTING text = text service = service computed = state-computed after = values
                                       CHANGING  entity = entity ).
      where = values-where.
      access->check_targets( service = service targets = values-targets ).
    ENDIF.
    LOOP AT state-restrictions INTO DATA(restriction).
      where = zcl_acap_query=>combine( first = where second = restriction ).
    ENDLOOP.

    DATA list TYPE string_table.
    LOOP AT state-columns ASSIGNING FIELD-SYMBOL(<column>).
      APPEND |{ sql( state = state text = <column>-sql ) } AS { <column>-slot }| TO list.
    ENDLOOP.
    APPEND `1 AS zz` TO list.
    APPEND `1 AS xset` TO list.
    DATA(body) = |SELECT { concat_lines_of( table = list sep = `, ` ) } FROM { zcl_acap_source=>from( entity ) } AS p|
              && concat_lines_of( table = VALUE string_table( FOR j IN state-joins ( j-text ) ) ).
    IF where IS NOT INITIAL.
      body = body && | WHERE { sql( state = state text = where ) }|.
    ENDIF.
    IF state-order IS INITIAL.
      state-order = default_order( state ).
    ENDIF.
    state-name = add_query( body ).
    state-base = abap_false.
    CLEAR: state-filters, state-restrictions, state-computed, state-joins.
    LOOP AT state-columns ASSIGNING <column>.
      <column>-sql = |p~{ <column>-slot }|.
    ENDLOOP.
  ENDMETHOD.


  METHOD extend.
    DATA(list) = VALUE string_table( ( pass( state ) ) ).
    LOOP AT added INTO DATA(column).
      APPEND |{ column-sql } AS { column-slot }| TO list.
    ENDLOOP.
    state-name = add_query( |SELECT { concat_lines_of( table = list sep = `, ` ) } FROM { state-name } AS p| ).
    LOOP AT added INTO column.
      column-sql = |p~{ column-slot }|.
      APPEND column TO state-columns.
      IF column-hidden = abap_false.
        LOOP AT state-shapes ASSIGNING FIELD-SYMBOL(<shape>).
          APPEND column TO <shape>.
        ENDLOOP.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD add_query.
    IF lines( queries ) >= max_queries.
      RAISE EXCEPTION bad( `$apply is too complex: fewer concat( ) and rollup( ) inside each other` ).
    ENDIF.
    result = |+r{ lines( queries ) + 1 }|.
    APPEND |{ result } AS ( { body } ){ replace( val = exposes sub = `&` with = result ) }| TO queries.
  ENDMETHOD.


  METHOD pass.
    DATA list TYPE string_table.
    LOOP AT state-columns INTO DATA(column).
      APPEND |p~{ column-slot } AS { column-slot }| TO list.
    ENDLOOP.
    APPEND `p~zz AS zz` TO list.
    APPEND `p~xset AS xset` TO list.
    result = concat_lines_of( table = list sep = `, ` ).
  ENDMETHOD.


  METHOD sort_text.
    DATA list TYPE string_table.
    LOOP AT order INTO DATA(sort).
      " plain names: over( ) takes no source~column
      APPEND |{ sort-slot } { COND string( WHEN sort-descending = abap_true THEN `DESCENDING` ELSE `ASCENDING` ) }| TO list.
    ENDLOOP.
    result = COND #( WHEN list IS INITIAL THEN `zz ASCENDING` ELSE concat_lines_of( table = list sep = `, ` ) ).
  ENDMETHOD.


  METHOD window.
    result = COND string( WHEN state-partition IS NOT INITIAL
                          THEN |partition by { concat_lines_of( table = state-partition sep = `, ` ) } | )
          && |order by { sort_text( order ) }|.
  ENDMETHOD.


  METHOD check_hierarchy.
    IF entity-hierarchy IS INITIAL.
      RAISE EXCEPTION bad( |$apply: { entity-name } is not a hierarchy (@hierarchy)| ).
    ENDIF.
    IF nodes <> |$root/{ entity-name }| AND ( in_parent = abap_false OR is_context( nodes ) = abap_false ).
      " the tree of the entities below a parent is that of the path of the request, $root/Orders('A')/Items
      RAISE EXCEPTION bad( |$apply: { nodes } are not the hierarchy nodes, write $root/{ COND #( WHEN in_parent = abap_true THEN context ELSE entity-name ) }| ).
    ENDIF.
    IF qualifier <> entity-hierarchy-qualifier.
      RAISE EXCEPTION bad( |$apply: { entity-name } has no hierarchy { qualifier }, but { entity-hierarchy-qualifier }| ).
    ENDIF.
    IF property <> entity-fields[ name = entity-hierarchy-node ]-prop.
      RAISE EXCEPTION bad( |$apply: { property } is not the node property of { qualifier }| ).
    ENDIF.
  ENDMETHOD.


  METHOD check_nodes.
    IF state-partition IS NOT INITIAL.
      " known gap: a tree for each group
      RAISE EXCEPTION unsupported( `$apply: a hierarchy inside groupby( ) is not implemented` ).
    ENDIF.
    IF state-aggregated = abap_true OR state-shapes IS NOT INITIAL.
      RAISE EXCEPTION bad( `$apply: a hierarchy needs entities, which are gone after an aggregation or concat( )` ).
    ENDIF.
  ENDMETHOD.


  METHOD whole.
    result = start( COND #( WHEN in_parent = abap_true THEN extra ) ).
    IF restriction IS NOT INITIAL.
      APPEND restriction TO result-restrictions.
    ENDIF.
    IF order IS NOT INITIAL.
      order_of( EXPORTING items = order CHANGING state = result ).
    ENDIF.
    flush( CHANGING state = result ).
  ENDMETHOD.


  METHOD node_slot.
    result = state-columns[ name = entity-fields[ name = entity-hierarchy-node ]-prop ]-slot.
  ENDMETHOD.


  METHOD is_context.
    IF find( val = nodes sub = `$root/` ) <> 0.
      RETURN.
    ENDIF.
    " the keys may come in another order, or as one value without a name
    DATA(named) = zcl_acap_url=>parse_path( path    = replace( val = substring( val = nodes off = 6 ) sub = `%` with = `%25` occ = 0 )
                                            service = service ).
    DATA(asked) = zcl_acap_url=>parse_path( path = context service = service ).
    SORT named-keys BY field.
    SORT asked-keys BY field.
    result = xsdbool( named-entity = asked-entity AND named-keys = asked-keys AND named-nav = asked-nav
                      AND named-nav_has_key = abap_false ).
  ENDMETHOD.


  METHOD is_moved.
    IF entity-draft-root IS INITIAL OR only_active = abap_true OR zcl_acap_source=>has_drafts( entity-draft-root_table ) = abap_false.
      RETURN.
    ENDIF.
    DATA(user) = cl_abap_context_info=>get_user_technical_name( ).
    DATA(from) = |{ to_upper( entity-draft-table ) } AS d INNER JOIN ZACAP_DRAFT_ADM AS x ON x~{ zcl_acap_draft_model=>uuid } = d~{ zcl_acap_draft_model=>uuid } |
              && |LEFT OUTER JOIN { to_upper( entity-source ) } AS a ON a~{ entity-hierarchy-node } = d~{ entity-hierarchy-node }|.
    DATA(where) = |x~created_by = @user AND ( a~{ entity-hierarchy-node } IS NULL |
               && |OR a~{ entity-hierarchy-parent_field } <> d~{ entity-hierarchy-parent_field } )|.
    DATA found TYPE i.
    SELECT COUNT( * ) FROM (from) WHERE (where) INTO @found.
    result = xsdbool( found > 0 ).
  ENDMETHOD.


  METHOD rank_nodes.
    TYPES:
      BEGIN OF ty_place,
        parent TYPE i,
        first  TYPE i,
        latest TYPE i,
        next   TYPE i,
        rank   TYPE i,
        level  TYPE i,
        last   TYPE i,
        up     TYPE i,
        down   TYPE i,
      END OF ty_place,
      BEGIN OF ty_index,
        id    TYPE string,
        index TYPE i,
      END OF ty_index.
    DATA places TYPE STANDARD TABLE OF ty_place WITH EMPTY KEY.
    DATA indexes TYPE HASHED TABLE OF ty_index WITH UNIQUE KEY id.
    DATA(id_name) = |{ kind }_ID|.
    DATA(up_name) = |{ kind }_UP|.
    LOOP AT nodes ASSIGNING FIELD-SYMBOL(<node>).
      ASSIGN COMPONENT id_name OF STRUCTURE <node> TO FIELD-SYMBOL(<id>).
      INSERT VALUE #( id = |{ <id> }| index = sy-tabix ) INTO TABLE indexes.
      APPEND VALUE #( up = nowhere down = nowhere ) TO places.
    ENDLOOP.
    LOOP AT nodes ASSIGNING <node>.
      DATA(current) = sy-tabix.
      ASSIGN COMPONENT up_name OF STRUCTURE <node> TO <id>.
      READ TABLE indexes INTO DATA(above) WITH TABLE KEY id = |{ <id> }|.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      places[ current ]-parent = above-index.
      ASSIGN places[ above-index ] TO FIELD-SYMBOL(<parent>).
      IF <parent>-first = 0.
        <parent>-first = current.
      ELSE.
        places[ <parent>-latest ]-next = current.
      ENDIF.
      <parent>-latest = current.
    ENDLOOP.

    " down to the first child, then to the next one, then up. What hangs on no root is never reached: a ring
    DATA(counter) = 0.
    LOOP AT places TRANSPORTING NO FIELDS WHERE parent = 0.
      current = sy-tabix.
      WHILE current > 0.
        ASSIGN places[ current ] TO FIELD-SYMBOL(<here>).
        counter = counter + 1.
        <here>-rank = counter.
        IF <here>-parent = 0.
          <here>-level = 1.
        ELSE.
          ASSIGN places[ <here>-parent ] TO <parent>.
          <here>-level = <parent>-level + 1.
          <here>-up = COND #( WHEN nodes[ <here>-parent ]-zstart = 1 THEN 1
                              WHEN <parent>-up < nowhere THEN <parent>-up + 1 ELSE nowhere ).
        ENDIF.
        IF <here>-first > 0.
          current = <here>-first.
          CONTINUE.
        ENDIF.
        WHILE current > 0.
          ASSIGN places[ current ] TO <here>.
          <here>-last = counter.
          IF <here>-parent = 0.
            current = 0.
            EXIT.
          ENDIF.
          ASSIGN places[ <here>-parent ] TO <parent>.
          <parent>-down = nmin( val1 = <parent>-down
                                val2 = COND i( WHEN nodes[ current ]-zstart = 1 THEN 1 WHEN <here>-down < nowhere THEN <here>-down + 1 ELSE nowhere ) ).
          IF <here>-next > 0.
            current = <here>-next.
            EXIT.
          ENDIF.
          current = <here>-parent.
        ENDWHILE.
      ENDWHILE.
    ENDLOOP.
    LOOP AT nodes ASSIGNING <node>.
      DATA(place_of) = places[ sy-tabix ].
      IF place_of-rank > 0.
        APPEND VALUE #( step = step t_id = <node>-t_id n_id = <node>-n_id x_id = <node>-x_id zrank = place_of-rank zlevel = place_of-level
                        zlast = place_of-last zstart = <node>-zstart zup = place_of-up zdown = place_of-down ) TO result.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD own_tree.
    DATA(slot) = node_slot( rows ).
    DATA(kind) = substring( val = slot len = 1 ).
    IF kind <> `t` AND kind <> `n` AND kind <> `x`.
      RAISE EXCEPTION unsupported( `$apply: a tree with drafts needs a key of at most 128 characters` ).
    ENDIF.
    DATA(parent) = entity-hierarchy-parent_field.
    DATA(parent_name) = COND string( WHEN line_exists( entity-fields[ name = parent ] ) THEN entity-fields[ name = parent ]-prop ELSE |${ parent }| ).
    DATA(found) = add_query( |SELECT p~{ slot } AS znode, p~{ rows-columns[ name = parent_name ]-slot } AS zparent, |
                          && |ROW_NUMBER( ) OVER( ORDER BY { sort_text( rows-order ) } ) AS zsib FROM { rows-name } AS p| ).
    DATA(mark) = `0 AS zstart`.
    DATA(starts) = ``.
    IF start-name IS NOT INITIAL.
      mark = `CASE WHEN s~zz = 1 THEN 1 ELSE 0 END AS zstart`.
      starts = | LEFT OUTER JOIN { start-name } AS s ON s~{ node_slot( start ) } = r~znode|.
    ENDIF.
    DATA(nodes) = read_nodes( |SELECT r~znode AS { kind }_id, r~zparent AS { kind }_up, r~zsib AS zsib, { mark } FROM { found } AS r{ starts } ORDER BY zsib| ).
    expand_steps = expand_steps + 1.
    APPEND LINES OF rank_nodes( nodes = nodes kind = to_upper( kind ) step = expand_steps ) TO expands.
    result = add_query( |SELECT t~{ kind }_id AS znode, t~zrank AS zrank, t~zlevel AS zlevel, t~zlast AS zlast, t~zstart AS zstart, |
                     && |t~zup AS zup, t~zdown AS zdown FROM +rt AS t WHERE t~step = { expand_steps }| ).
    own_query = result.
  ENDMETHOD.


  METHOD read_nodes.
    DATA(statement) = statement( main ).
    DATA(tree) = expands.
    zcl_acap_filter=>host_values( EXPORTING filter = values
                                  IMPORTING u1 = DATA(u1) u2 = DATA(u2) u3 = DATA(u3) u4 = DATA(u4)
                                            d1 = DATA(d1) d2 = DATA(d2) d3 = DATA(d3) d4 = DATA(d4) ).
    TRY.
        WITH (statement) INTO CORRESPONDING FIELDS OF TABLE @result.
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_error cx_sy_arithmetic_error cx_sy_conversion_error INTO DATA(error).
        RAISE EXCEPTION bad( |$apply could not be run: { error->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.


  METHOD tree.
    IF is_moved( ) = abap_true.
      result = own_tree( rows = rows start = start ).
      RETURN.
    ENDIF.
    DATA(node) = entity-hierarchy-node.
    DATA(parent) = entity-hierarchy-parent_field.
    DATA(association) = |_{ entity-hierarchy-parent }|.
    DATA(found) = add_query( |SELECT p~{ node_slot( rows ) } AS znode, ROW_NUMBER( ) OVER( ORDER BY { sort_text( rows-order ) } ) AS zsib, 1 AS zz |
                          && |FROM { rows-name } AS p| ).

    " HIERARCHY needs a source with an association to itself: that of the table entity, redirected to the rows of the
    " request. The parent field must be handed on unchanged, so a flag says who is a root. ORPHANS ROOT would do
    " that too, but ends in an error when there is a ring
    DATA(mark) = ``.
    DATA(starts) = ``.
    IF start-name IS NOT INITIAL.
      mark = `, CASE WHEN s~zz = 1 THEN 1 ELSE 0 END AS zstart`.
      starts = | LEFT OUTER JOIN { start-name } AS s ON s~{ node_slot( start ) } = p~{ node }|.
    ENDIF.
    DATA(source) = add_query(
      body    = |SELECT p~{ node } AS znode, p~{ parent } AS zparent, r~zsib AS zsib, CASE WHEN x~zz = 1 THEN 0 ELSE 1 END AS zroot{ mark } |
             && |FROM { to_upper( entity-source ) } AS p INNER JOIN { found } AS r ON r~znode = p~{ node } |
             && |LEFT OUTER JOIN { found } AS x ON x~znode = p~{ parent }{ starts }|
      exposes = | WITH ASSOCIATIONS ( \\{ association } REDIRECTED TO & VIA p )| ).
    result = add_query(
      body    = |SELECT h~znode, h~hierarchy_rank AS zrank, h~hierarchy_level AS zlevel, h~hierarchy_rank + h~hierarchy_tree_size - 1 AS zlast|
             && |{ COND string( WHEN mark IS NOT INITIAL THEN `, h~zstart` ) } |
             && |FROM HIERARCHY( SOURCE { source } CHILD TO PARENT ASSOCIATION { association } START WHERE zroot = 1 SIBLINGS ORDER BY zsib ) AS h|
      " for HIERARCHY_ANCESTORS and HIERARCHY_DESCENDANTS
      exposes = COND #( WHEN mark IS NOT INITIAL THEN ` WITH HIERARCHY h` ) ).
  ENDMETHOD.


  METHOD attach.
    DATA(marked) = add_query( |SELECT h~znode, h~zrank, h~zlevel, h~zlast, CASE WHEN { shown } THEN 1 ELSE 0 END AS zshown FROM { tree } AS h{ joins }| ).
    " zcum: how many nodes are shown up to this one. That of the last node below, less its own, is the number shown below
    DATA(counted) = add_query( |SELECT m~znode, m~zrank, m~zlevel, m~zlast, m~zshown, SUM( zshown ) OVER( ORDER BY zrank ) AS zcum FROM { marked } AS m| ).

    TYPES:
      BEGIN OF ty_added,
        name   TYPE string,
        source TYPE string,
        edm    TYPE string,
        length TYPE i,
        hidden TYPE abap_bool,
      END OF ty_added.
    TYPES ty_all_added TYPE STANDARD TABLE OF ty_added WITH EMPTY KEY.
    DATA(all_added) = VALUE ty_all_added(
      ( name = `LimitedDescendantCount` source = `l~zcum - t~zcum` edm = `Edm.Int64` )
      ( name = `DistanceFromRoot` source = `t~zlevel - 1` edm = `Edm.Int64` )
      ( name = `DrillState` edm = `Edm.String` length = 9
        source = `CASE WHEN t~zlast = t~zrank THEN 'leaf' WHEN l~zcum > t~zcum THEN 'expanded' ELSE 'collapsed' END` )
      ( name = `LimitedRank` source = `t~zcum - 1` edm = `Edm.Int64` )
      " its place in the whole tree, children first
      ( name = `$position` source = `t~zlast - t~zlevel` edm = `Edm.Int64` hidden = abap_true ) ).
    " a second hierarchical transformation replaces what the first one said
    DATA added TYPE ty_columns.
    DATA list TYPE string_table.
    LOOP AT all_added INTO DATA(item).
      DELETE state-columns WHERE name = item-name.
      DATA(slot) = slot_for( name = item-name edm = item-edm length = item-length ).
      APPEND VALUE #( name = item-name slot = slot sql = |p~{ slot }| edm = item-edm length = item-length
                      hidden = item-hidden ) TO added.
      APPEND |{ item-source } AS { slot }| TO list.
    ENDLOOP.
    state-name = add_query( |SELECT { pass( state ) }, { concat_lines_of( table = list sep = `, ` ) } FROM { state-name } AS p |
                         && |INNER JOIN { counted } AS t ON t~znode = p~{ node_slot( state ) } |
                         && |INNER JOIN { counted } AS l ON l~zrank = t~zlast WHERE t~zshown = 1| ).
    APPEND LINES OF added TO state-columns.
    IF sorted_by IS NOT INITIAL.
      state-order = VALUE #( ( slot = added[ name = COND #( WHEN sorted_by = `rank` THEN `LimitedRank` ELSE `$position` ) ]-slot ) ).
    ENDIF.
  ENDMETHOD.


  METHOD relatives.
    DATA(syntax) = |$apply: write { name }($root/{ entity-name },<qualifier>,<node property>,<transformations>[,<distance>][,keep start])|.
    DATA(parts) = zcl_acap_url=>split_top( text = args separator = `,` ).
    IF lines( parts ) < 4 OR lines( parts ) > 6.
      RAISE EXCEPTION bad( syntax ).
    ENDIF.
    check_hierarchy( nodes = condense( parts[ 1 ] ) qualifier = condense( parts[ 2 ] ) property = condense( parts[ 3 ] ) ).
    check_nodes( state ).
    DATA(distance) = all_levels.
    DATA(keep_start) = abap_false.
    LOOP AT parts INTO DATA(part) FROM 5.
      part = condense( part ).
      IF part = `keep start` AND sy-tabix = lines( parts ).
        keep_start = abap_true.
      ELSEIF matches( val = part pcre = `[1-9][0-9]{0,5}` ) AND sy-tabix = 5.
        distance = CONV #( part ).
      ELSE.
        RAISE EXCEPTION bad( syntax ).
      ENDIF.
    ENDLOOP.

    " the nodes to start from are found in the rows as they are here
    DATA(start) = state.
    chain( EXPORTING text = parts[ 4 ] depth = depth + 1 CHANGING state = start ).
    check_nodes( start ).
    flush( CHANGING state = start ).
    flush( CHANGING state = state ).

    DATA(tree) = tree( rows = COND #( WHEN state-closed = abap_true THEN state ELSE whole( ) ) start = start ).
    " the distance of an ancestor is negative
    DATA(nearest) = COND i( WHEN keep_start = abap_true THEN 0 ELSE 1 ).
    DATA(related) = add_query( |SELECT DISTINCT n~znode, 1 AS zz FROM |
      && COND string( WHEN tree = own_query
                      THEN |{ tree } AS n WHERE n~{ COND #( WHEN name = `ancestors` THEN `zdown` ELSE `zup` ) } <= { distance }|
                        && COND #( WHEN keep_start = abap_true THEN ` OR n~zstart = 1` )
                      WHEN name = `ancestors`
                      THEN |HIERARCHY_ANCESTORS( SOURCE { tree } START WHERE zstart = 1 ) AS n WHERE n~hierarchy_distance BETWEEN { 0 - distance } AND { 0 - nearest }|
                      ELSE |HIERARCHY_DESCENDANTS( SOURCE { tree } START WHERE zstart = 1 ) AS n WHERE n~hierarchy_distance BETWEEN { nearest } AND { distance }| ) ).
    DATA(shown) = `n~zz = 1`.
    DATA(joins) = | LEFT OUTER JOIN { related } AS n ON n~znode = h~znode|.
    IF state-closed = abap_false.
      shown = shown && ` AND k~zz = 1`.
      joins = |{ joins } LEFT OUTER JOIN { state-name } AS k ON k~{ node_slot( state ) } = h~znode|.
    ENDIF.
    attach( EXPORTING tree = tree shown = shown joins = joins CHANGING state = state ).
    state-closed = xsdbool( state-closed = abap_true AND name = `ancestors` AND distance = all_levels ).
  ENDMETHOD.


  METHOD traverse.
    DATA(parts) = zcl_acap_url=>split_top( text = args separator = `,` ).
    IF lines( parts ) < 4.
      RAISE EXCEPTION bad( |$apply: write traverse($root/{ entity-name },<qualifier>,<node property>,preorder[,<property> desc]), or postorder| ).
    ENDIF.
    check_hierarchy( nodes = condense( parts[ 1 ] ) qualifier = condense( parts[ 2 ] ) property = condense( parts[ 3 ] ) ).
    check_nodes( state ).
    DATA(direction) = condense( parts[ 4 ] ).
    IF direction <> `preorder` AND direction <> `postorder`.
      RAISE EXCEPTION bad( |$apply: traverse( ) goes in preorder or postorder, not { direction }| ).
    ENDIF.
    DELETE parts TO 4.
    LOOP AT parts INTO DATA(part) WHERE table_line CS `(`.
      " known gap: transformations run for every node
      RAISE EXCEPTION unsupported( `$apply: traverse( ) with transformations is not implemented` ).
    ENDLOOP.
    IF parts IS NOT INITIAL.
      order_of( EXPORTING items = parts CHANGING state = state ).
    ENDIF.
    flush( CHANGING state = state ).
    " the rows here say which nodes are shown
    DATA(tree) = tree( COND #( WHEN state-closed = abap_true THEN state ELSE whole( parts ) ) ).
    attach( EXPORTING tree      = tree
                      shown     = `k~zz = 1`
                      joins     = | LEFT OUTER JOIN { state-name } AS k ON k~{ node_slot( state ) } = h~znode|
                      sorted_by = COND #( WHEN direction = `preorder` THEN `rank` ELSE `position` )
            CHANGING  state     = state ).
  ENDMETHOD.


  METHOD top_levels.
    DATA nodes TYPE string.
    DATA qualifier TYPE string.
    DATA property TYPE string.
    DATA wishes TYPE ty_expands.
    DATA shown_nodes TYPE ty_expands.
    DATA(levels) = all_levels.
    DATA(key) = entity-fields[ name = entity-keys[ 1 ] ].
    DATA(kind) = category( edm = key-edm length = key-length ).
    LOOP AT zcl_acap_url=>split_top( text = args separator = `,` ) INTO DATA(part).
      DATA(name) = condense( substring_before( val = part sub = `=` ) ).
      DATA(value) = condense( substring_after( val = part sub = `=` ) ).
      CASE name.
        WHEN `HierarchyNodes`.
          nodes = value.
        WHEN `HierarchyQualifier`.
          qualifier = replace( val = value pcre = `^'(.*)'$` with = `$1` ).
        WHEN `NodeProperty`.
          property = replace( val = value pcre = `^'(.*)'$` with = `$1` ).
        WHEN `Levels`.
          IF value = `null`.
            CONTINUE.
          ENDIF.
          IF NOT matches( val = value pcre = `[0-9]{1,18}` ) OR value CO `0`.
            RAISE EXCEPTION bad( `$apply: Levels of TopLevels( ) is a whole number from 1` ).
          ENDIF.
          levels = nmin( val1 = CONV int8( value ) val2 = all_levels ).
        WHEN `ExpandLevels`.
          DATA(list) = zcl_axp_json_tree=>parse( value ).
          IF list->get_kind( ) <> zif_axp_json_node=>kind-array.
            RAISE EXCEPTION bad( `$apply: write ExpandLevels=[{"NodeID":"...","Levels":1}]` ).
          ENDIF.
          DO list->size( ) TIMES.
            DATA(item) = list->at( sy-index ).
            DATA(expand) = node_of( id = item->get( `NodeID` )->as_string( ) kind = kind ).
            expand-levels = all_levels.
            IF item->has( `Levels` ).
              IF item->get( `Levels` )->get_kind( ) <> zif_axp_json_node=>kind-null.
                DATA(wanted) = item->get( `Levels` )->as_number( ).
                IF wanted < 0 OR frac( wanted ) <> 0.
                  RAISE EXCEPTION bad( `$apply: Levels in ExpandLevels is a whole number from 0, or null for all` ).
                ENDIF.
                expand-levels = nmin( val1 = wanted val2 = all_levels ).
              ENDIF.
            ENDIF.
            " a node named twice: the first counts
            IF NOT line_exists( wishes[ t_id = expand-t_id n_id = expand-n_id x_id = expand-x_id ] ).
              APPEND expand TO wishes.
            ENDIF.
          ENDDO.
        WHEN `Show`.
          DATA(ids) = zcl_axp_json_tree=>parse( replace( val = value sub = `'` with = `"` occ = 0 ) ).
          IF ids->get_kind( ) <> zif_axp_json_node=>kind-array.
            RAISE EXCEPTION bad( `$apply: write Show=["<node>",...]` ).
          ENDIF.
          DO ids->size( ) TIMES.
            APPEND node_of( id = ids->at( sy-index )->as_string( ) kind = kind ) TO shown_nodes.
          ENDDO.
        WHEN OTHERS.
          RAISE EXCEPTION bad( |$apply: TopLevels( ) has no parameter { name }| ).
      ENDCASE.
    ENDLOOP.
    check_hierarchy( nodes = nodes qualifier = qualifier property = property ).
    check_nodes( state ).
    flush( CHANGING state = state ).
    " the tree is that of the rows: a node whose parent was filtered out is a root
    DATA(tree) = tree( state ).
    DATA(or_shown) = ``.
    DATA(shown_join) = ``.
    IF shown_nodes IS NOT INITIAL.
      " a node of Show and all above it, whatever is collapsed
      expand_steps = expand_steps + 1.
      LOOP AT shown_nodes INTO expand.
        expand-step = expand_steps.
        APPEND expand TO expands.
      ENDLOOP.
      DATA(asked) = add_query( |SELECT h~zrank FROM { tree } AS h INNER JOIN +rt AS t ON t~{ kind }_id = h~znode AND t~step = { expand_steps }| ).
      DATA(always) = add_query( |SELECT DISTINCT h~zrank, 1 AS zz FROM { tree } AS h |
                             && |INNER JOIN { asked } AS s ON s~zrank >= h~zrank AND s~zrank <= h~zlast| ).
      or_shown = ` OR w~zz = 1`.
      shown_join = | LEFT OUTER JOIN { always } AS w ON w~zrank = h~zrank|.
    ENDIF.
    IF wishes IS INITIAL.
      attach( EXPORTING tree = tree shown = |h~zlevel <= { levels }{ or_shown }| joins = shown_join sorted_by = `rank` CHANGING state = state ).
      RETURN.
    ENDIF.

    expand_steps = expand_steps + 1.
    LOOP AT wishes INTO expand.
      expand-step = expand_steps.
      APPEND expand TO expands.
    ENDLOOP.
    " zlimit: the last level shown below a node of ExpandLevels, up to the next such node
    DATA(limits) = add_query( |SELECT h~zrank, h~zlast, h~zlevel + t~levels AS zlimit FROM { tree } AS h |
                           && |INNER JOIN +rt AS t ON t~{ kind }_id = h~znode AND t~step = { expand_steps }| ).
    " the nearest such node above each node has the highest rank of those whose ranks enclose it
    DATA(nearest) = add_query( |SELECT h~zrank, MAX( e~zrank ) AS znear FROM { tree } AS h |
                            && |LEFT OUTER JOIN { limits } AS e ON e~zrank < h~zrank AND e~zlast >= h~zrank GROUP BY h~zrank| ).
    DATA(judged) = add_query( |SELECT h~zrank, h~zlast, CASE WHEN h~zlevel > coalesce( e~zlimit, { levels } ) THEN 1 ELSE 0 END AS zdeep |
                           && |FROM { tree } AS h INNER JOIN { nearest } AS b ON b~zrank = h~zrank |
                           && |LEFT OUTER JOIN { limits } AS e ON e~zrank = b~znear| ).
    " such a node may be hidden itself: then all below it is, whatever its own number says
    DATA(below) = add_query( |SELECT DISTINCT h~zrank, 1 AS zz FROM { tree } AS h |
                          && |INNER JOIN { judged } AS g ON g~zrank < h~zrank AND g~zlast >= h~zrank |
                          && |INNER JOIN { limits } AS e ON e~zrank = g~zrank WHERE g~zdeep = 1| ).
    attach( EXPORTING tree      = tree
                      shown     = |( v~zdeep = 0 AND o~zz IS NULL ){ or_shown }|
                      joins     = | INNER JOIN { judged } AS v ON v~zrank = h~zrank LEFT OUTER JOIN { below } AS o ON o~zrank = h~zrank{ shown_join }|
                      sorted_by = `rank`
            CHANGING  state     = state ).
  ENDMETHOD.


  METHOD statement.
    DATA parts TYPE string_table.
    DATA(needed) = main.
    DATA(index) = lines( queries ).
    WHILE index > 0.
      " a query reads only queries before it
      IF contains( val = needed pcre = |(?:FROM\|JOIN\|SOURCE)\\s\\+r{ index }\\b| ).
        INSERT queries[ index ] INTO parts INDEX 1.
        needed = |{ needed } { queries[ index ] }|.
      ENDIF.
      index = index - 1.
    ENDWHILE.
    IF find( val = needed sub = ` +rt AS t` ) >= 0.
      INSERT `+rt AS ( SELECT i~step, i~t_id, i~n_id, i~x_id, i~levels, i~zrank, i~zlevel, i~zlast, i~zstart, i~zup, i~zdown FROM @tree AS i )`
        INTO parts INDEX 1.
    ENDIF.
    result = zcl_acap_source=>with( |{ concat_lines_of( table = parts sep = `, ` ) } { main }| ).
  ENDMETHOD.


  METHOD read.
    DATA(statement) = statement( main ).
    " +rt in the statement
    DATA(tree) = expands.
    " host variables of the date, time and decimal values of the conditions, named in the statement
    zcl_acap_filter=>host_values( EXPORTING filter = values
                                  IMPORTING u1 = DATA(u1) u2 = DATA(u2) u3 = DATA(u3) u4 = DATA(u4)
                                            d1 = DATA(d1) d2 = DATA(d2) d3 = DATA(d3) d4 = DATA(d4) ).

    TRY.
        IF skip > 0.
          WITH (statement) INTO CORRESPONDING FIELDS OF TABLE @result INDICATORS NULL STRUCTURE missing
            UP TO @rows ROWS OFFSET @skip.
        ELSE.
          WITH (statement) INTO CORRESPONDING FIELDS OF TABLE @result INDICATORS NULL STRUCTURE missing
            UP TO @rows ROWS.
        ENDIF.
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_error cx_sy_arithmetic_error cx_sy_conversion_error INTO DATA(error).
        " what the database cannot do, such as grouping or sorting by a long text
        RAISE EXCEPTION bad( |$apply could not be run: { error->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
