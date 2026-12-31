"! Turns a $filter into an ABAP SQL condition. Property names come from the model, literals are
"! checked against the type of the property and quoted; nothing else of the request reaches the SQL.
CLASS zcl_acap_filter DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE .

  PUBLIC SECTION.
    TYPES ty_stamps TYPE STANDARD TABLE OF utclong WITH EMPTY KEY.
    TYPES ty_numbers TYPE STANDARD TABLE OF decfloat34 WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_filter,
        "! Empty when there is no filter
        where   TYPE string,
        "! Values of the host variables @u1, @u2, ... used in where
        stamps  TYPE ty_stamps,
        "! Values of the host variables @d1, @d2, ... used in where
        numbers TYPE ty_numbers,
        "! True when where has sub-selects (any, all, a path through an association): the entity must be read
        "! with the alias p
        aliased TYPE abap_bool,
        "! Aliases used so far: a later condition of the same statement numbers on from here
        counter TYPE i,
        "! Names of the other entities the condition reaches into
        targets TYPE string_table,
      END OF ty_filter.

    "! Most host variables of each kind in one filter
    CONSTANTS max_stamps TYPE i VALUE 4.

    "! The values of the host variables @u1..@u4 and @d1..@d4 that a condition names: a statement with a dynamic
    "! condition has to have variables of those names
    CLASS-METHODS host_values
      IMPORTING filter TYPE ty_filter
      EXPORTING u1     TYPE utclong
                u2     TYPE utclong
                u3     TYPE utclong
                u4     TYPE utclong
                d1     TYPE decfloat34
                d2     TYPE decfloat34
                d3     TYPE decfloat34
                d4     TYPE decfloat34.

    "! service: needed for any, all and paths through an association (the targets are entities of the service)
    CLASS-METHODS parse
      IMPORTING text          TYPE string
                entity        TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service OPTIONAL
                " $compute properties the filter may name
                computed      TYPE zif_acap_url=>ty_computeds OPTIONAL
                " conditions already built for the same statement: host variables are numbered after theirs
                after         TYPE ty_filter OPTIONAL
                " for the statement of a view: columns are written with p~, and there are no host variables
                embedded      TYPE abap_bool DEFAULT abap_false
                " a character that stands for any text in contains( ), as * does in $search
                wildcard      TYPE string OPTIONAL
                " an empty text or number is null, see empty_is_null
                empty_is_null TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE ty_filter
      RAISING   zcx_axp_http_error.

    "! $compute=price mul quantity as total,toupper(name) as upper: the SQL of each expression.
    "! The expressions read the entity with the alias p.
    CLASS-METHODS compute
      IMPORTING text          TYPE string
                entity        TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service OPTIONAL
                empty_is_null TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_computeds
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_token,
        "! W word, S string, ( ) , or E end
        kind TYPE c LENGTH 1,
        text TYPE string,
      END OF ty_token.
    TYPES:
      "! One step of a path through to-one associations (Project/Owner/name): a sub-select of the target
      BEGIN OF ty_hop,
        alias         TYPE string,
        "! the alias the link fields of the parent are read from (p, or the alias of the step before)
        parent        TYPE string,
        links         TYPE zif_acap_model=>ty_composition-links,
        target_source TYPE string,
        target_key    TYPE string,
      END OF ty_hop.
    TYPES ty_hops TYPE STANDARD TABLE OF ty_hop WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_operand,
        "! F property, S string, N number, D date, T time, Z date and time, B boolean, 0 null,
        "! C the number of children of a composition (Tasks/$count; text is the sub-select),
        "! E an expression (text is its SQL, field-edm the type of its value)
        kind  TYPE c LENGTH 1,
        field TYPE zif_acap_model=>ty_field,
        text  TYPE string,
        "! tolower or toupper
        fn    TYPE string,
        "! alias and ~ in front of the column, such as c1~; empty for the entity of the request
        qual  TYPE string,
        "! the associations a path went through (Project/Owner/name): the comparison is wrapped in EXISTS
        hops  TYPE ty_hops,
      END OF ty_operand,
      ty_operands TYPE STANDARD TABLE OF ty_operand WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_scope,
        var    TYPE string,
        entity TYPE zif_acap_model=>ty_entity,
        alias  TYPE string,
      END OF ty_scope.

    CONSTANTS max_lambdas TYPE i VALUE 5.
    "! max_lambdas above what earlier conditions of the statement used; a $search needs one for each word and path
    DATA most_aliases TYPE i VALUE max_lambdas.

    DATA tokens TYPE STANDARD TABLE OF ty_token WITH EMPTY KEY.
    DATA position TYPE i.
    "! the entity of the request (scope 1, alias p) and the entities of the lambda variables being read
    DATA scopes TYPE STANDARD TABLE OF ty_scope WITH EMPTY KEY.
    DATA service TYPE zif_acap_model=>ty_service.
    DATA counter TYPE i.
    DATA aliased TYPE abap_bool.
    DATA targets TYPE string_table.
    "! What names without a path belong to, and the entity of the request ($it)
    DATA entity TYPE zif_acap_model=>ty_entity.
    DATA root TYPE zif_acap_model=>ty_entity.
    DATA stamps TYPE ty_stamps.
    DATA numbers TYPE ty_numbers.
    DATA computed TYPE zif_acap_url=>ty_computeds.
    "! The SQL goes into a select list or into the statement of a view: every column names its table, and values
    "! are literals, since there are no host variables
    DATA embedded TYPE abap_bool.
    DATA wildcard TYPE string.
    "! For @assert: is null also finds what the tables of ACAP hold for null, an empty text and the number 0. An
    "! empty date or time stamp is null already in the columns that ZCL_ACAP_ASSERT gives
    DATA empty_is_null TYPE abap_bool.
    "! The conditions of a case expression are being read
    DATA in_case TYPE abap_bool.

    "! The number of children: a scalar sub-select. filter: Tasks/$count($filter=...), whose tokens come next
    METHODS count_operand
      IMPORTING parts         TYPE string_table
                start         TYPE i
                owner         TYPE zif_acap_model=>ty_entity
                alias         TYPE string
                hops          TYPE ty_hops
      RETURNING VALUE(result) TYPE ty_operand
      RAISING   zcx_axp_http_error.
    "! case(condition:value,...,true:value), behind the opening parenthesis
    METHODS case_function
      RETURNING VALUE(result) TYPE ty_operand
      RAISING   zcx_axp_http_error.
    "! Values of one kind for the branches of case and the arguments of coalesce. type: the category of all
    METHODS branch_values
      IMPORTING values        TYPE ty_operands
                name          TYPE string
      EXPORTING edm           TYPE string
                texts         TYPE string_table
                hops          TYPE ty_hops
      RAISING   zcx_axp_http_error.
    "! A text as a literal: a string, or characters where an expression takes no string
    METHODS quoted
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE string.
    "! cast( ..., Edm.String ): a value as OData writes it, 2026-12-31 or true
    METHODS text_of
      IMPORTING operand       TYPE ty_operand
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! The seconds of a time or time stamp without their decimals
    METHODS whole_second
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
    "! The time of a time or time stamp as the number hhmmss
    METHODS time_number
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.

    "! Arithmetic of OData, lowest first: add sub, then mul div divby mod, then the minus sign and parentheses
    METHODS operand RETURNING VALUE(result) TYPE ty_operand RAISING zcx_axp_http_error.
    METHODS term RETURNING VALUE(result) TYPE ty_operand RAISING zcx_axp_http_error.
    METHODS unary RETURNING VALUE(result) TYPE ty_operand RAISING zcx_axp_http_error.
    "! A literal, a property, a path or a function
    METHODS atom RETURNING VALUE(result) TYPE ty_operand RAISING zcx_axp_http_error.
    METHODS function
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE ty_operand
      RAISING   zcx_axp_http_error.
    METHODS arithmetic
      IMPORTING left          TYPE ty_operand
                op            TYPE string
                right         TYPE ty_operand
      RETURNING VALUE(result) TYPE ty_operand
      RAISING   zcx_axp_http_error.
    "! I whole number, P decimal, F floating point, S text, D date, T time, Z date and time, B boolean; else initial
    CLASS-METHODS category
      IMPORTING operand       TYPE ty_operand
      RETURNING VALUE(result) TYPE string.
    "! An operand as SQL inside an expression: columns with their alias, literals quoted or cast
    METHODS sql_of
      IMPORTING operand       TYPE ty_operand
                float         TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! The date of a time stamp as the number yyyymmdd
    METHODS date_number
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
    "! A comparison with an expression on one side: ABAP SQL takes it on the left only
    METHODS compare_expression
      IMPORTING left          TYPE ty_operand
                op            TYPE string
                right         TYPE ty_operand
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! True when the parenthesis at the current position groups a value, not a condition
    METHODS is_value_group RETURNING VALUE(result) TYPE abap_bool.
    METHODS unsupported
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.

    METHODS constructor
      IMPORTING entity  TYPE zif_acap_model=>ty_entity
                service TYPE zif_acap_model=>ty_service OPTIONAL.
    "! Items/any(i: i/qty gt 5) and Items/all(...): EXISTS and NOT EXISTS over the children
    METHODS lambda IMPORTING depth TYPE i RETURNING VALUE(result) TYPE string RAISING zcx_axp_http_error.
    "! A comparison on a property reached through an association is true when the target exists and it holds
    METHODS wrap_via
      IMPORTING left          TYPE ty_operand
                right         TYPE ty_operand OPTIONAL
                condition     TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! The condition inside one EXISTS sub-select per step of a path
    METHODS wrap_hops
      IMPORTING hops          TYPE ty_hops
                condition     TYPE string
      RETURNING VALUE(result) TYPE string.
    "! Where a path starts: a lambda variable (its entity and alias) or the entity of the request
    METHODS begin
      IMPORTING parts         TYPE string_table
      EXPORTING start         TYPE i
                current       TYPE zif_acap_model=>ty_entity
                alias         TYPE string.
    "! Follows the to-one associations parts[ first ] to parts[ last ]
    METHODS walk
      IMPORTING parts         TYPE string_table
                first         TYPE i
                last          TYPE i
      CHANGING  current       TYPE zif_acap_model=>ty_entity
                alias         TYPE string
                hops          TYPE ty_hops
      RAISING   zcx_axp_http_error.
    METHODS path_operand
      IMPORTING word          TYPE string
      RETURNING VALUE(result) TYPE ty_operand
      RAISING   zcx_axp_http_error.
    METHODS bad
      IMPORTING message       TYPE string
      RETURNING VALUE(result) TYPE REF TO zcx_axp_http_error.
    METHODS tokenize IMPORTING text TYPE string RAISING zcx_axp_http_error.
    METHODS peek RETURNING VALUE(result) TYPE ty_token.
    METHODS next RETURNING VALUE(result) TYPE ty_token.
    METHODS is_word IMPORTING word TYPE string RETURNING VALUE(result) TYPE abap_bool.
    METHODS expect IMPORTING kind TYPE c RAISING zcx_axp_http_error.
    METHODS or_expr IMPORTING depth TYPE i RETURNING VALUE(result) TYPE string RAISING zcx_axp_http_error.
    METHODS and_expr IMPORTING depth TYPE i RETURNING VALUE(result) TYPE string RAISING zcx_axp_http_error.
    METHODS not_expr IMPORTING depth TYPE i RETURNING VALUE(result) TYPE string RAISING zcx_axp_http_error.
    METHODS primary IMPORTING depth TYPE i RETURNING VALUE(result) TYPE string RAISING zcx_axp_http_error.
    METHODS text_function RETURNING VALUE(result) TYPE string RAISING zcx_axp_http_error.
    METHODS comparison RETURNING VALUE(result) TYPE string RAISING zcx_axp_http_error.
    METHODS in_list IMPORTING left TYPE ty_operand RETURNING VALUE(result) TYPE string RAISING zcx_axp_http_error.
    METHODS compare
      IMPORTING left          TYPE ty_operand
                op            TYPE string
                right         TYPE ty_operand
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS word_operand
      IMPORTING word          TYPE string
      RETURNING VALUE(result) TYPE ty_operand
      RAISING   zcx_axp_http_error.
    METHODS column IMPORTING operand TYPE ty_operand RETURNING VALUE(result) TYPE string.
    METHODS literal
      IMPORTING operand       TYPE ty_operand
                field         TYPE zif_acap_model=>ty_field
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    METHODS side
      IMPORTING operand       TYPE ty_operand
                other         TYPE ty_operand
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_filter IMPLEMENTATION.

  METHOD host_values.
    u1 = VALUE #( filter-stamps[ 1 ] OPTIONAL ).
    u2 = VALUE #( filter-stamps[ 2 ] OPTIONAL ).
    u3 = VALUE #( filter-stamps[ 3 ] OPTIONAL ).
    u4 = VALUE #( filter-stamps[ 4 ] OPTIONAL ).
    d1 = VALUE #( filter-numbers[ 1 ] OPTIONAL ).
    d2 = VALUE #( filter-numbers[ 2 ] OPTIONAL ).
    d3 = VALUE #( filter-numbers[ 3 ] OPTIONAL ).
    d4 = VALUE #( filter-numbers[ 4 ] OPTIONAL ).
  ENDMETHOD.


  METHOD constructor.
    me->entity = entity.
    me->root = entity.
    me->service = service.
    APPEND VALUE #( entity = entity alias = `p` ) TO scopes.
  ENDMETHOD.


  METHOD bad.
    result = zcx_axp_http_error=>bad_request( message = message ).
  ENDMETHOD.


  METHOD lambda.
    DATA(word) = next( )-text.
    SPLIT word AT `/` INTO TABLE DATA(parts).
    DATA(quantifier) = parts[ lines( parts ) ].
    DELETE parts INDEX lines( parts ).
    DATA owner TYPE ty_scope.
    DATA hops TYPE ty_hops.
    DATA(nav_name) = parts[ lines( parts ) ].
    begin( EXPORTING parts = parts IMPORTING start = DATA(start) current = owner-entity alias = owner-alias ).
    DATA(collection_index) = lines( parts ).
    IF collection_index < start.
      RAISE EXCEPTION bad( |$filter: { parts[ 1 ] } is a variable, not a collection; write { parts[ 1 ] }/collection/{ quantifier }(...)| ).
    ENDIF.
    " Project/Tasks/any(...): the steps before the collection are to-one associations
    walk( EXPORTING parts = parts first = start last = collection_index - 1
          CHANGING current = owner-entity alias = owner-alias hops = hops ).
    IF line_exists( owner-entity-associations[ name = nav_name ] ).
      RAISE EXCEPTION bad( |$filter: { nav_name } is a single entity; write { nav_name }/property instead of { quantifier }| ).
    ENDIF.
    READ TABLE owner-entity-collections INTO DATA(composition) WITH KEY name = nav_name.
    IF sy-subrc <> 0.
      RAISE EXCEPTION bad( |$filter: { owner-entity-name } has no collection { nav_name }| ).
    ENDIF.
    READ TABLE service-entities INTO DATA(child) WITH KEY name = composition-target.
    IF sy-subrc <> 0.
      RAISE EXCEPTION bad( `$filter: any and all are not available here` ).
    ENDIF.
    IF counter >= most_aliases.
      RAISE EXCEPTION bad( |$filter: at most { max_lambdas } any, all or association paths are possible| ).
    ENDIF.
    counter = counter + 1.
    DATA(alias) = |c{ counter }|.
    aliased = abap_true.
    APPEND child-name TO targets.

    expect( '(' ).
    DATA(predicate) = ``.
    IF peek( )-kind = ')'.
      IF quantifier = `all`.
        RAISE EXCEPTION bad( `$filter: all needs a variable and a condition` ).
      ENDIF.
      next( ).
    ELSE.
      DATA(var_token) = next( ).
      DATA(var) = ``.
      IF var_token-kind = 'W' AND matches( val = var_token-text pcre = `[A-Za-z_][A-Za-z0-9_]*:` ).
        var = substring( val = var_token-text len = strlen( var_token-text ) - 1 ).
      ELSEIF var_token-kind = 'W' AND matches( val = var_token-text pcre = `[A-Za-z_][A-Za-z0-9_]*:.+` ).
        " the condition follows the colon without a space: leave it for the next read
        var = substring_before( val = var_token-text sub = `:` ).
        position = position - 1.
        tokens[ position + 1 ]-text = substring_after( val = var_token-text sub = `:` ).
      ELSE.
        RAISE EXCEPTION bad( |$filter: write { quantifier }(variable: condition); '{ var_token-text }' is no variable| ).
      ENDIF.
      IF line_exists( scopes[ var = var ] ).
        RAISE EXCEPTION bad( |$filter: the variable { var } is used twice| ).
      ENDIF.
      APPEND VALUE #( var = var entity = child alias = alias ) TO scopes.
      predicate = or_expr( depth + 1 ).
      DELETE scopes INDEX lines( scopes ).
      expect( ')' ).
    ENDIF.

    DATA(inner) = |SELECT { alias }~{ child-keys[ 1 ] } FROM { zcl_acap_source=>from( child ) } AS { alias } WHERE |.
    LOOP AT composition-links INTO DATA(link).
      inner = inner && COND string( WHEN sy-tabix > 1 THEN ` AND ` ) && |{ alias }~{ link-child_field } = { owner-alias }~{ link-parent_field }|.
    ENDLOOP.
    IF quantifier = `any`.
      result = |EXISTS ( { inner }{ COND string( WHEN predicate IS NOT INITIAL THEN | AND ( { predicate } )| ) } )|.
    ELSE.
      result = |NOT EXISTS ( { inner } AND NOT ( { predicate } ) )|.
    ENDIF.
    result = wrap_hops( hops = hops condition = result ).
  ENDMETHOD.


  METHOD path_operand.
    " variable/property, association/property, association/association/property (to-one steps),
    " and collection/$count, where the collection may also follow such steps
    SPLIT word AT `/` INTO TABLE DATA(parts).
    DATA(total) = lines( parts ).
    begin( EXPORTING parts = parts IMPORTING start = DATA(start) current = DATA(current) alias = DATA(alias) ).
    DATA hops TYPE ty_hops.
    DATA(is_count) = xsdbool( parts[ total ] = `$count` ).
    DATA(last_step) = total - COND i( WHEN is_count = abap_true THEN 2 ELSE 1 ).
    walk( EXPORTING parts = parts first = start last = last_step
          CHANGING current = current alias = alias hops = hops ).

    IF is_count = abap_true.
      result = count_operand( parts = parts start = start owner = current alias = alias hops = hops ).
      RETURN.
    ENDIF.

    DATA(property) = parts[ total ].
    IF total < start.
      RAISE EXCEPTION bad( |$filter: { word } is no property| ).
    ENDIF.
    READ TABLE current-fields INTO DATA(field) WITH KEY prop = property.
    IF sy-subrc <> 0.
      RAISE EXCEPTION bad( |$filter: { current-name } has no property { property }| ).
    ENDIF.
    IF field-virtual = abap_true.
      RAISE EXCEPTION bad( |$filter: { property } is a virtual property; it has no column to filter on| ).
    ENDIF.
    result = VALUE #( kind = 'F' field = field hops = hops qual = alias && `~` ).
  ENDMETHOD.


  METHOD count_operand.
    DATA(total) = lines( parts ).
    DATA(collection_name) = COND string( WHEN total - 1 >= start THEN parts[ total - 1 ] ).
    READ TABLE owner-collections INTO DATA(composition) WITH KEY name = collection_name.
    IF sy-subrc <> 0.
      RAISE EXCEPTION bad( |$filter: { concat_lines_of( table = parts sep = `/` ) }: $count belongs to a collection of { owner-name }| ).
    ENDIF.
    READ TABLE service-entities INTO DATA(child) WITH KEY name = composition-target.
    IF sy-subrc <> 0.
      RAISE EXCEPTION bad( `$filter: $count is not available here` ).
    ENDIF.
    IF counter >= most_aliases.
      RAISE EXCEPTION bad( |$filter: at most { max_lambdas } any, all, $count or association paths are possible| ).
    ENDIF.
    counter = counter + 1.
    aliased = abap_true.
    DATA(child_alias) = |c{ counter }|.
    APPEND child-name TO targets.
    DATA(sub) = |( SELECT COUNT( * ) FROM { zcl_acap_source=>from( child ) } AS { child_alias } WHERE |.
    LOOP AT composition-links INTO DATA(link).
      sub = sub && COND string( WHEN sy-tabix > 1 THEN ` AND ` ) && |{ child_alias }~{ link-child_field } = { alias }~{ link-parent_field }|.
    ENDLOOP.
    IF peek( )-kind = '('.
      " Tasks/$count($filter=...): names without a path are those of the child
      next( ).
      DATA(first) = peek( ).
      IF first-kind <> 'W' OR NOT first-text CP `$filter=*`.
        RAISE EXCEPTION bad( `$filter: $count takes ($filter=...) only` ).
      ENDIF.
      DATA(rest) = substring( val = first-text off = 8 ).
      IF rest IS INITIAL.
        next( ).
      ELSE.
        tokens[ position + 1 ]-text = rest.
      ENDIF.
      DATA(outer_scopes) = scopes.
      DATA(outer_entity) = entity.
      DATA(outer_computed) = computed.
      CLEAR computed.
      scopes = VALUE #( ( entity = child alias = child_alias ) ).
      entity = child.
      sub = |{ sub } AND ( { or_expr( 1 ) } )|.
      scopes = outer_scopes.
      entity = outer_entity.
      computed = outer_computed.
      expect( ')' ).
    ENDIF.
    result = VALUE #( kind = 'C' text = sub && ` )` hops = hops field = VALUE #( edm = `Edm.Int32` prop = `$count` ) ).
  ENDMETHOD.


  METHOD begin.
    current = scopes[ 1 ]-entity.
    alias = scopes[ 1 ]-alias.
    start = 1.
    " $it is the entity of the request, also inside any, all and $count
    IF parts[ 1 ] = `$it`.
      current = root.
      alias = `p`.
      aliased = abap_true.
      start = 2.
      RETURN.
    ENDIF.
    " a lambda variable: its entity is read as the alias of the sub-select
    READ TABLE scopes INTO DATA(scope) WITH KEY var = parts[ 1 ].
    IF sy-subrc = 0 AND parts[ 1 ] IS NOT INITIAL.
      current = scope-entity.
      alias = scope-alias.
      start = 2.
    ENDIF.
  ENDMETHOD.


  METHOD walk.
    DATA(index) = first.
    WHILE index <= last.
      DATA(segment) = parts[ index ].
      READ TABLE current-associations INTO DATA(association) WITH KEY name = segment.
      IF sy-subrc <> 0.
        IF line_exists( current-collections[ name = segment ] ).
          RAISE EXCEPTION bad( |$filter: { segment } is a collection; use { segment }/any(x: ...), { segment }/all(x: ...) or { segment }/$count| ).
        ENDIF.
        RAISE EXCEPTION bad( |$filter: { current-name } has no navigation property { segment }| ).
      ENDIF.
      READ TABLE service-entities INTO DATA(target) WITH KEY name = association-target.
      IF sy-subrc <> 0.
        RAISE EXCEPTION bad( `$filter: paths through an association are not available here` ).
      ENDIF.
      IF counter >= most_aliases.
        RAISE EXCEPTION bad( |$filter: at most { max_lambdas } any, all, $count or association paths are possible| ).
      ENDIF.
      counter = counter + 1.
      aliased = abap_true.
      DATA(hop_alias) = |c{ counter }|.
      " the other version of the same entity, and who has the draft, are no secret of another entity
      IF association-of_draft = abap_false.
        APPEND target-name TO targets.
      ENDIF.
      APPEND VALUE #( alias = hop_alias parent = alias links = association-links
                      target_source = zcl_acap_source=>from( target ) target_key = target-keys[ 1 ] ) TO hops.
      current = target.
      alias = hop_alias.
      index = index + 1.
    ENDWHILE.
  ENDMETHOD.


  METHOD wrap_hops.
    result = condition.
    " the innermost step first: each step puts its sub-select around what is inside
    DO lines( hops ) TIMES.
      DATA(hop) = hops[ lines( hops ) - sy-index + 1 ].
      DATA(inner) = |SELECT { hop-alias }~{ hop-target_key } FROM { hop-target_source } AS { hop-alias } WHERE |.
      LOOP AT hop-links INTO DATA(link).
        inner = inner && COND string( WHEN sy-tabix > 1 THEN ` AND ` )
             && |{ hop-alias }~{ link-child_field } = { hop-parent }~{ link-parent_field }|.
      ENDLOOP.
      result = |EXISTS ( { inner } AND ( { result } ) )|.
    ENDDO.
  ENDMETHOD.


  METHOD wrap_via.
    " the steps of the left path, then those of the right one, inside each other: both targets must exist
    result = wrap_hops( hops = VALUE ty_hops( ( LINES OF left-hops ) ( LINES OF right-hops ) ) condition = condition ).
  ENDMETHOD.


  METHOD parse.
    " a $search has its own limit
    IF strlen( text ) > 4096 AND wildcard IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$filter is longer than 4096 characters` ).
    ENDIF.
    DATA(filter) = NEW zcl_acap_filter( entity = entity service = service ).
    filter->computed = computed.
    filter->embedded = embedded.
    filter->wildcard = wildcard.
    filter->empty_is_null = empty_is_null.
    filter->most_aliases = after-counter + COND i( WHEN wildcard IS INITIAL THEN max_lambdas ELSE 50 ).
    filter->stamps = after-stamps.
    filter->numbers = after-numbers.
    filter->counter = after-counter.
    filter->tokenize( text ).
    IF filter->tokens IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$filter is empty` ).
    ENDIF.
    result-where = filter->or_expr( 0 ).
    IF filter->position < lines( filter->tokens ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |Unexpected '{ filter->peek( )-text }' in $filter| ).
    ENDIF.
    result-stamps = filter->stamps.
    result-numbers = filter->numbers.
    result-aliased = filter->aliased.
    result-counter = filter->counter.
    result-targets = filter->targets.
  ENDMETHOD.


  METHOD tokenize.
    DATA(index) = 0.
    DATA(length) = strlen( text ).
    WHILE index < length.
      DATA(ch) = substring( val = text off = index len = 1 ).
      IF ch = ` ` OR ch = cl_abap_char_utilities=>horizontal_tab.
        index = index + 1.
      ELSEIF ch = `(` OR ch = `)` OR ch = `,`.
        APPEND VALUE #( kind = ch text = ch ) TO tokens.
        index = index + 1.
      ELSEIF ch = `'`.
        DATA(value) = ``.
        DATA(closed) = abap_false.
        index = index + 1.
        WHILE index < length AND closed = abap_false.
          ch = substring( val = text off = index len = 1 ).
          IF ch = `'`.
            IF index + 1 < length AND substring( val = text off = index + 1 len = 1 ) = `'`.
              value = value && `'`.
              index = index + 2.
            ELSE.
              closed = abap_true.
              index = index + 1.
            ENDIF.
          ELSE.
            value = value && ch.
            index = index + 1.
          ENDIF.
        ENDWHILE.
        IF closed = abap_false.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A quote in $filter is not closed` ).
        ENDIF.
        APPEND VALUE #( kind = 'S' text = value ) TO tokens.
      ELSE.
        DATA(word) = ``.
        WHILE index < length.
          ch = substring( val = text off = index len = 1 ).
          IF ch = ` ` OR ch = `(` OR ch = `)` OR ch = `,` OR ch = cl_abap_char_utilities=>horizontal_tab.
            EXIT.
          ENDIF.
          " case(done:'x'): the text is a value of its own
          IF ch = `'` AND word IS NOT INITIAL AND substring( val = word off = strlen( word ) - 1 ) = `:`.
            EXIT.
          ENDIF.
          word = word && ch.
          index = index + 1.
        ENDWHILE.
        APPEND VALUE #( kind = 'W' text = word ) TO tokens.
      ENDIF.
    ENDWHILE.
  ENDMETHOD.


  METHOD peek.
    result = COND #( WHEN position < lines( tokens ) THEN tokens[ position + 1 ] ELSE VALUE #( kind = 'E' text = `the end` ) ).
  ENDMETHOD.


  METHOD next.
    result = peek( ).
    position = position + 1.
  ENDMETHOD.


  METHOD is_word.
    DATA(token) = peek( ).
    result = xsdbool( token-kind = 'W' AND token-text = word ).
  ENDMETHOD.


  METHOD expect.
    DATA(token) = next( ).
    IF token-kind <> kind.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: expected '{ kind }' but found '{ token-text }'| ).
    ENDIF.
  ENDMETHOD.


  METHOD or_expr.
    IF depth > 20.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$filter is nested too deeply` ).
    ENDIF.
    result = and_expr( depth ).
    WHILE is_word( `or` ).
      next( ).
      result = |( { result } OR { and_expr( depth ) } )|.
    ENDWHILE.
  ENDMETHOD.


  METHOD and_expr.
    result = not_expr( depth ).
    WHILE is_word( `and` ).
      next( ).
      result = |( { result } AND { not_expr( depth ) } )|.
    ENDWHILE.
  ENDMETHOD.


  METHOD not_expr.
    IF is_word( `not` ).
      next( ).
      result = |NOT ( { not_expr( depth ) } )|.
    ELSE.
      result = primary( depth ).
    ENDIF.
  ENDMETHOD.


  METHOD primary.
    DATA(token) = peek( ).
    IF token-kind = '(' AND is_value_group( ) = abap_false.
      next( ).
      result = or_expr( depth + 1 ).
      expect( ')' ).
      RETURN.
    ENDIF.
    IF token-kind = 'W' AND position + 1 < lines( tokens ) AND tokens[ position + 2 ]-kind = '('
        AND matches( val = token-text pcre = `[A-Za-z_][A-Za-z0-9_]*(/[A-Za-z_][A-Za-z0-9_]*)*/(any|all)` ).
      result = lambda( depth ).
      RETURN.
    ENDIF.
    IF token-kind = 'W' AND ( token-text = `contains` OR token-text = `startswith` OR token-text = `endswith` )
        AND position + 1 < lines( tokens ) AND tokens[ position + 2 ]-kind = '('.
      result = text_function( ).
      RETURN.
    ENDIF.
    IF token-kind = 'W' AND token-text = `isof` AND position + 1 < lines( tokens ) AND tokens[ position + 2 ]-kind = '('.
      " the types are known from the declaration: the answer is the same for every row
      next( ).
      next( ).
      DATA(subject) = operand( ).
      expect( ',' ).
      DATA(type_name) = next( )-text.
      expect( ')' ).
      result = COND #( WHEN subject-field-edm = type_name THEN `1 = 1` ELSE `1 = 0` ).
      RETURN.
    ENDIF.
    result = comparison( ).
  ENDMETHOD.


  METHOD is_value_group.
    " the word after the matching parenthesis says what it was: an operator of a value, or not
    DATA(depth) = 0.
    LOOP AT tokens INTO DATA(token) FROM position + 1.
      IF token-kind = '('.
        depth = depth + 1.
      ELSEIF token-kind = ')'.
        depth = depth - 1.
        IF depth = 0.
          DATA(after) = sy-tabix + 1.
          IF after <= lines( tokens ) AND tokens[ after ]-kind = 'W'.
            result = xsdbool( matches( val = tokens[ after ]-text pcre = `add|sub|mul|div|divby|mod|eq|ne|gt|ge|lt|le|in` ) ).
          ENDIF.
          RETURN.
        ENDIF.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD text_function.
    DATA(name) = next( )-text.
    expect( '(' ).
    DATA(subject) = operand( ).
    expect( ',' ).
    DATA(value) = operand( ).
    expect( ')' ).
    IF ( subject-kind <> 'F' AND subject-kind <> 'E' ) OR subject-field-edm <> `Edm.String` OR value-kind <> 'S'.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ name } needs a string property and a string in quotes| ).
    ENDIF.
    IF subject-kind = 'F' AND subject-field-length > 0 AND strlen( value-text ) > subject-field-length.
      result = `1 = 0`.
      RETURN.
    ENDIF.
    DATA(escaped) = replace( val = value-text sub = `#` with = `##` occ = 0 ).
    escaped = replace( val = escaped sub = `%` with = `#%` occ = 0 ).
    escaped = replace( val = escaped sub = `_` with = `#_` occ = 0 ).
    IF wildcard IS NOT INITIAL.
      escaped = replace( val = escaped sub = wildcard with = `%` occ = 0 ).
    ENDIF.
    DATA(pattern) = SWITCH string( name
                      WHEN `contains`   THEN `%` && escaped && `%`
                      WHEN `startswith` THEN escaped && `%`
                      ELSE `%` && escaped ).
    DATA(source) = COND string( WHEN subject-kind = 'E' THEN subject-text ELSE column( subject ) ).
    result = wrap_via( left = subject condition = |{ source } LIKE { quoted( pattern ) } ESCAPE '#'| ).
  ENDMETHOD.


  METHOD comparison.
    DATA(left) = operand( ).
    " a Boolean property alone is a condition: flag, not flag, flag and ...
    IF left-kind = 'F' AND left-field-edm = `Edm.Boolean`
        AND ( peek( )-kind <> 'W' OR is_word( `and` ) OR is_word( `or` ) ).
      result = wrap_via( left = left condition = |{ column( left ) } = 'X'| ).
      RETURN.
    ENDIF.
    IF left-kind = 'E' AND left-field-edm = `Edm.Boolean`
        AND ( peek( )-kind <> 'W' OR is_word( `and` ) OR is_word( `or` ) ).
      result = wrap_via( left = left condition = |{ left-text } = 'X'| ).
      RETURN.
    ENDIF.
    DATA(token) = next( ).
    IF token-kind <> 'W'.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: an operator was expected, not '{ token-text }'| ).
    ENDIF.
    IF token-text = `in`.
      result = in_list( left ).
      RETURN.
    ENDIF.
    DATA(op) = SWITCH string( token-text
                 WHEN `eq` THEN `=` WHEN `ne` THEN `<>` WHEN `gt` THEN `>`
                 WHEN `ge` THEN `>=` WHEN `lt` THEN `<` WHEN `le` THEN `<=` ).
    IF op IS INITIAL.
      IF token-text = `has`.
        RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                                code    = `NOT_IMPLEMENTED`
                                                message = |$filter operator { token-text } is not implemented yet| ).
      ENDIF.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: unknown operator '{ token-text }'| ).
    ENDIF.
    result = compare( left = left op = op right = operand( ) ).
  ENDMETHOD.


  METHOD in_list.
    IF left-kind <> 'F' AND left-kind <> 'E'.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$filter: in needs a property or a function on its left` ).
    ENDIF.
    expect( '(' ).
    DATA(items) = VALUE string_table( ).
    IF left-kind = 'E'.
      " an expression: one comparison for each value
      DO.
        IF lines( items ) >= 100.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$filter: in takes at most 100 values` ).
        ENDIF.
        APPEND compare( left = left op = `=` right = operand( ) ) TO items.
        IF peek( )-kind <> ','.
          EXIT.
        ENDIF.
        next( ).
      ENDDO.
      expect( ')' ).
      result = |( { concat_lines_of( table = items sep = ` OR ` ) } )|.
      RETURN.
    ENDIF.
    DO.
      DATA(item) = operand( ).
      IF item-kind = 'F' OR item-kind = '0'.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$filter: in takes values in quotes, numbers or dates` ).
      ENDIF.
      IF lines( items ) >= 100.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$filter: in takes at most 100 values` ).
      ENDIF.
      " a value the property cannot hold simply matches nothing
      IF left-field-edm = `Edm.String` AND left-field-length > 0 AND strlen( item-text ) > left-field-length.
        APPEND `''` TO items.
      ELSE.
        APPEND literal( operand = item field = left-field ) TO items.
      ENDIF.
      IF peek( )-kind = ','.
        next( ).
      ELSE.
        EXIT.
      ENDIF.
    ENDDO.
    expect( ')' ).
    result = wrap_via( left = left condition = |{ column( left ) } IN ( { concat_lines_of( table = items sep = `, ` ) } )| ).
  ENDMETHOD.


  METHOD side.
    result = COND #( WHEN operand-kind = 'F' THEN column( operand ) ELSE literal( operand = operand field = other-field ) ).
  ENDMETHOD.


  METHOD compare.
    " in a case expression a literal does not fit every type of date column, the number yyyymmdd does
    IF ( empty_is_null = abap_true OR in_case = abap_true ) AND category( left ) = `D` AND category( right ) = `D`
        AND ( left-kind = 'F' OR right-kind = 'F' ).
      DATA(first) = left.
      DATA(second) = right.
      IF first-kind = 'F'.
        first = VALUE #( BASE first kind = 'E' text = date_number( sql_of( left ) ) ).
      ENDIF.
      IF second-kind = 'F'.
        second = VALUE #( BASE second kind = 'E' text = date_number( sql_of( right ) ) ).
      ENDIF.
      result = compare_expression( left = first op = op right = second ).
      RETURN.
    ENDIF.
    IF left-kind = 'E' OR right-kind = 'E'.
      result = compare_expression( left = left op = op right = right ).
      RETURN.
    ENDIF.
    IF left-kind = '0' OR right-kind = '0'.
      " null is what the JSON shows as null: an initial date or timestamp (and a value the table does not hold);
      " a text or a number is never null
      DATA(subject) = COND ty_operand( WHEN left-kind = '0' THEN right ELSE left ).
      IF subject-kind <> 'F' OR ( op <> `=` AND op <> `<>` ).
        RAISE EXCEPTION bad( `$filter: null is compared with a property, with eq or ne` ).
      ENDIF.
      " SiblingEntity/IsActiveEntity eq null, which SAP Fiori elements sends with every list: a column says it
      IF lines( subject-hops ) = 1 AND subject-field-name = zcl_acap_draft_model=>flag
          AND line_exists( subject-hops[ 1 ]-links[ parent_field = `zsibling` ] ).
        result = |{ subject-hops[ 1 ]-parent }~{ zcl_acap_draft_model=>own_sibling } { COND string( WHEN op = `=` THEN `=` ELSE `<>` ) } ' '|.
        RETURN.
      ENDIF.
      DATA(name) = column( subject ).
      DATA(is_null) = |{ name } IS NULL|.
      CASE subject-field-edm.
        WHEN `Edm.String` OR `Edm.Guid` OR `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64` OR `Edm.Decimal` OR `Edm.Double`.
          IF empty_is_null = abap_true.
            DATA(nothing) = COND string( WHEN subject-field-edm = `Edm.Guid` THEN |'{ repeat( val = `0` occ = 32 ) }'|
                                         WHEN subject-field-edm <> `Edm.String` THEN `0`
                                         WHEN subject-field-type_kind = cl_abap_typedescr=>typekind_num
                                         THEN |'{ repeat( val = `0` occ = subject-field-length ) }'|
                                         ELSE `' '` ).
            is_null = |( { is_null } OR { name } = { nothing } )|.
          ENDIF.
        WHEN `Edm.Date`.
          IF empty_is_null = abap_false.
            " an empty date is in the year 1 or in none; see above for the literal
            is_null = COND #( WHEN in_case = abap_true THEN |( { is_null } OR coalesce( extract_year( { name } ), 1 ) <= 1 )|
                              ELSE |( { is_null } OR { name } = '00000000' )| ).
          ENDIF.
        WHEN `Edm.DateTimeOffset`.
          IF empty_is_null = abap_false.
            IF lines( stamps ) >= max_stamps.
              RAISE EXCEPTION bad( |$filter: at most { max_stamps } date and time values are possible| ).
            ENDIF.
            IF embedded = abap_true.
              RAISE EXCEPTION unsupported( `A date and time cannot be compared with null here` ).
            ENDIF.
            APPEND VALUE utclong( ) TO stamps.
            is_null = |( { is_null } OR { name } = @u{ lines( stamps ) } )|.
          ENDIF.
      ENDCASE.
      result = wrap_via( left = subject condition = COND string( WHEN op = `=` THEN is_null ELSE |NOT ( { is_null } )| ) ).
      " a property of an entity that is not there is null too
      IF op = `=` AND subject-hops IS NOT INITIAL.
        result = |( { result } OR NOT { wrap_hops( hops = subject-hops condition = `1 = 1` ) } )|.
      ENDIF.
      RETURN.
    ENDIF.
    IF left-kind = 'C' OR right-kind = 'C'.
      " the number of children: a scalar sub-select, which ABAP SQL takes on the right of a comparison only
      " known gap: ABAP SQL takes a scalar sub-select only on the right of a comparison, so two counts stay 501
      IF left-kind = 'C' AND right-kind = 'C'.
        RAISE EXCEPTION NEW zcx_axp_http_error( status = 501 code = `NOT_IMPLEMENTED`
                                                message = `$filter: comparing two $count values is not implemented` ).
      ENDIF.
      DATA(counted) = COND ty_operand( WHEN left-kind = 'C' THEN left ELSE right ).
      DATA(other) = COND ty_operand( WHEN left-kind = 'C' THEN right ELSE left ).
      DATA(count_op) = COND string( WHEN left-kind <> 'C' THEN op
                                    ELSE SWITCH string( op WHEN `>` THEN `<` WHEN `>=` THEN `<=` WHEN `<` THEN `>` WHEN `<=` THEN `>=` ELSE op ) ).
      IF other-kind = 'N' AND matches( val = other-text pcre = `-?[0-9]{1,9}` ).
        DATA(other_text) = other-text.
      ELSEIF other-kind = 'F' AND ( other-field-edm = `Edm.Int32` OR other-field-edm = `Edm.Int16` OR other-field-edm = `Edm.Int64` OR other-field-edm = `Edm.Byte` ).
        other_text = column( other ).
      ELSE.
        RAISE EXCEPTION bad( `$filter: $count is a whole number; compare it with a whole number` ).
      ENDIF.
      result = wrap_via( left = counted right = other condition = |{ other_text } { count_op } { counted-text }| ).
      RETURN.
    ENDIF.
    IF left-kind <> 'F' AND right-kind <> 'F'.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$filter: a comparison needs a property` ).
    ENDIF.
    " ABAP SQL wants the column on the left: 1 lt quantity is quantity gt 1
    IF left-kind <> 'F'.
      result = compare( left  = right
                        op    = SWITCH #( op WHEN `>` THEN `<` WHEN `>=` THEN `<=` WHEN `<` THEN `>` WHEN `<=` THEN `>=` ELSE op )
                        right = left ).
      RETURN.
    ENDIF.
    IF left-kind = 'F' AND right-kind = 'F' AND left-field-edm <> right-field-edm
        AND NOT ( category( left ) CA `IP` AND category( right ) CA `IP` ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request(
        message = |$filter: { left-field-prop } and { right-field-prop } have different types| ).
    ENDIF.
    " a string longer than the property can hold is equal to nothing
    DATA(property) = COND ty_operand( WHEN left-kind = 'F' THEN left ELSE right ).
    DATA(constant) = COND ty_operand( WHEN left-kind = 'F' THEN right ELSE left ).
    IF constant-kind = 'S' AND property-field-edm = `Edm.String`
        AND property-field-length > 0 AND strlen( constant-text ) > property-field-length.
      IF op = `=`.
        result = `1 = 0`.
        RETURN.
      ELSEIF op = `<>`.
        result = `1 = 1`.
        RETURN.
      ENDIF.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request(
        message = |$filter: the value is longer than { property-field-prop } can hold| ).
    ENDIF.
    IF property-field-edm = `Edm.Boolean` AND op <> `=` AND op <> `<>`.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: { property-field-prop } is a Boolean; compare it with eq or ne| ).
    ENDIF.
    " on the right ABAP SQL takes a column only with the name of its table
    DATA(on_right) = right.
    IF on_right-kind = 'F' AND on_right-qual IS INITIAL.
      on_right-qual = `p~`.
      aliased = abap_true.
    ENDIF.
    DATA(condition) = |{ side( operand = left other = right ) } { op } { side( operand = on_right other = left ) }|.
    " in OData null is not equal to a value, in SQL that is unknown: a field of an entity that is not there
    IF op = `<>` AND left-field-path IS NOT INITIAL AND right-kind <> 'F'.
      condition = |( { condition } OR { column( left ) } IS NULL )|.
    ENDIF.
    result = wrap_via( left = left right = right condition = condition ).
  ENDMETHOD.


  METHOD column.
    " inside any or all the properties of the entity of the request are read as p
    DATA(qual) = COND string( WHEN operand-qual IS NOT INITIAL THEN operand-qual
                              WHEN lines( scopes ) > 1 OR embedded = abap_true THEN `p~` ).
    DATA(name) = qual && operand-field-name.
    result = SWITCH #( operand-fn
                       WHEN `tolower` THEN |lower( { name } )|
                       WHEN `toupper` THEN |upper( { name } )|
                       ELSE name ).
  ENDMETHOD.


  METHOD operand.
    result = term( ).
    WHILE is_word( `add` ) OR is_word( `sub` ).
      DATA(op) = next( )-text.
      result = arithmetic( left = result op = op right = term( ) ).
    ENDWHILE.
  ENDMETHOD.


  METHOD term.
    result = unary( ).
    WHILE is_word( `mul` ) OR is_word( `div` ) OR is_word( `divby` ) OR is_word( `mod` ).
      DATA(op) = next( )-text.
      result = arithmetic( left = result op = op right = unary( ) ).
    ENDWHILE.
  ENDMETHOD.


  METHOD unary.
    DATA(token) = peek( ).
    IF token-kind = '('.
      next( ).
      result = operand( ).
      expect( ')' ).
      RETURN.
    ENDIF.
    DATA(zero) = VALUE ty_operand( kind = 'N' text = `0` ).
    IF token-kind = 'W' AND token-text = `-`.
      next( ).
      result = arithmetic( left = zero op = `sub` right = unary( ) ).
    ELSEIF token-kind = 'W' AND matches( val = token-text pcre = `-[A-Za-z_].*` ).
      " -price: take the minus off and read the rest
      tokens[ position + 1 ]-text = substring( val = token-text off = 1 ).
      result = arithmetic( left = zero op = `sub` right = unary( ) ).
    ELSE.
      result = atom( ).
    ENDIF.
  ENDMETHOD.


  METHOD atom.
    DATA(token) = next( ).
    CASE token-kind.
      WHEN 'S'.
        result = VALUE #( kind = 'S' text = token-text ).
      WHEN 'W'.
        IF peek( )-kind = '(' AND token-text CP `*/$count`.
          result = path_operand( token-text ).
        ELSEIF peek( )-kind = '('.
          result = function( token-text ).
        ELSE.
          result = word_operand( token-text ).
        ENDIF.
      WHEN OTHERS.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: a value was expected, not '{ token-text }'| ).
    ENDCASE.
  ENDMETHOD.


  METHOD unsupported.
    result = NEW #( status = 501 code = `NOT_IMPLEMENTED` message = message ).
  ENDMETHOD.


  METHOD function.
    expect( '(' ).
    IF name = `case`.
      result = case_function( ).
      RETURN.
    ENDIF.
    DATA args TYPE ty_operands.
    DATA(type_name) = ``.
    IF peek( )-kind <> ')'.
      DO.
        " cast( price, Edm.String ): the type is a name, not a value
        IF name = `cast` AND lines( args ) = 1.
          type_name = next( )-text.
        ELSE.
          APPEND operand( ) TO args.
        ENDIF.
        IF peek( )-kind <> ','.
          EXIT.
        ENDIF.
        next( ).
      ENDDO.
    ENDIF.
    expect( ')' ).

    IF name = `coalesce` AND lines( args ) >= 2.
      " not of OData: for calculated fields of a projection
      branch_values( EXPORTING values = args name = name IMPORTING edm = result-field-edm texts = DATA(texts) hops = result-hops ).
      result-kind = 'E'.
      result-text = |coalesce( { concat_lines_of( table = texts sep = `, ` ) } )|.
      RETURN.
    ENDIF.

    DATA(wanted) = SWITCH i( name
      WHEN `tolower` OR `toupper` OR `trim` OR `length` OR `year` OR `month` OR `day` OR `hour` OR `minute` OR `second`
        OR `round` OR `floor` OR `ceiling` OR `date` OR `time` OR `fractionalseconds` OR `totaloffsetminutes` THEN 1
      WHEN `indexof` OR `concat` THEN 2
      WHEN `substring` THEN COND #( WHEN lines( args ) = 3 THEN 3 ELSE 2 )
      WHEN `cast` THEN 1
      WHEN `now` OR `mindatetime` OR `maxdatetime` THEN 0
      ELSE -1 ).
    IF wanted < 0.
      " known gap: time, fractionalseconds, totalseconds, totaloffsetminutes and case are not built;
      " LIKE_REGEXPR (matchesPattern) is rejected in dynamic SQL
      RAISE EXCEPTION unsupported( |Function { name } is not implemented| ).
    ENDIF.
    IF lines( args ) <> wanted OR ( name = `cast` AND type_name IS INITIAL ).
      RAISE EXCEPTION bad( |{ name } takes { COND i( WHEN name = `cast` THEN 2 ELSE wanted ) } arguments| ).
    ENDIF.

    CASE name.
      WHEN `now`.
        result = VALUE #( kind = 'E' text = `utcl_current( )` field-edm = `Edm.DateTimeOffset` ).
        RETURN.
      WHEN `mindatetime`.
        result = VALUE #( kind = 'Z' text = `0001-01-01T00:00:00Z` ).
        RETURN.
      WHEN `maxdatetime`.
        result = VALUE #( kind = 'Z' text = `9999-12-31T23:59:59Z` ).
        RETURN.
    ENDCASE.

    DATA(first) = args[ 1 ].
    DATA(kind) = category( first ).
    result = VALUE #( kind = 'E' field-edm = `Edm.String` ).
    LOOP AT args INTO DATA(arg).
      APPEND LINES OF arg-hops TO result-hops.
    ENDLOOP.

    CASE name.
      WHEN `tolower` OR `toupper`.
        IF kind <> `S`.
          RAISE EXCEPTION bad( |{ name } needs a string| ).
        ENDIF.
        IF first-kind = 'S'.
          result = first.
          result-text = COND #( WHEN name = `tolower` THEN to_lower( first-text ) ELSE to_upper( first-text ) ).
        ELSEIF first-kind = 'F' AND first-fn IS INITIAL.
          " the column keeps its place, so the usual comparison and literal checks apply
          result = first.
          result-fn = name.
        ELSE.
          result-text = |{ COND string( WHEN name = `tolower` THEN `lower` ELSE `upper` ) }( { sql_of( first ) } )|.
        ENDIF.
      WHEN `trim`.
        IF kind <> `S`.
          RAISE EXCEPTION bad( `trim needs a string` ).
        ENDIF.
        result-text = |ltrim( rtrim( { sql_of( first ) }, ' ' ), ' ' )|.
      WHEN `length`.
        IF kind <> `S`.
          RAISE EXCEPTION bad( `length needs a string` ).
        ENDIF.
        result-field-edm = `Edm.Int32`.
        result-text = |length( { sql_of( first ) } )|.
      WHEN `indexof` OR `concat`.
        DATA(second) = args[ 2 ].
        IF kind <> `S` OR category( second ) <> `S`.
          RAISE EXCEPTION bad( |{ name } needs two strings| ).
        ENDIF.
        IF name = `indexof`.
          result-field-edm = `Edm.Int32`.
          result-text = COND #( WHEN second-kind = 'S' AND second-text IS INITIAL THEN `0`
                                ELSE |( instr( { sql_of( first ) }, { sql_of( second ) } ) - 1 )| ).
        ELSEIF first-kind = 'S' AND first-text IS INITIAL.
          result-text = sql_of( second ).
        ELSEIF second-kind = 'S' AND second-text IS INITIAL.
          result-text = sql_of( first ).
        ELSEIF first-kind = 'S' AND substring( val = first-text off = strlen( first-text ) - 1 ) = ` `.
          " concat drops the trailing blanks of a literal: concat_with_space puts them back
          DATA(head) = replace( val = first-text pcre = `\x20+$` with = `` ).
          DATA(blanks) = strlen( first-text ) - strlen( head ).
          result-text = |concat_with_space( { cl_abap_dyn_prg=>quote( head ) }, { sql_of( second ) }, { blanks } )|.
        ELSEIF second-kind = 'S' AND substring( val = second-text off = strlen( second-text ) - 1 ) = ` `.
          " known gap: trailing blanks at the very end of a text are not kept by the database
          result-text = |concat( { sql_of( first ) }, { sql_of( second ) } )|.
        ELSE.
          result-text = |concat( { sql_of( first ) }, { sql_of( second ) } )|.
        ENDIF.
      WHEN `substring`.
        IF kind <> `S` OR category( args[ 2 ] ) <> `I` OR ( lines( args ) = 3 AND category( args[ 3 ] ) <> `I` ).
          RAISE EXCEPTION bad( `substring needs a string, a start and optionally a length` ).
        ENDIF.
        " OData counts from 0, ABAP SQL from 1
        DATA(from) = args[ 2 ].
        DATA(start) = COND string( WHEN from-kind = 'N' THEN |{ CONV i( from-text ) + 1 }|
                                   ELSE |{ sql_of( from ) } + 1| ).
        DATA(count) = COND string( WHEN lines( args ) = 3 THEN sql_of( args[ 3 ] ) ELSE |length( { sql_of( first ) } )| ).
        result-text = |substring( { sql_of( first ) }, { start }, { count } )|.
      WHEN `year` OR `month` OR `day` OR `hour` OR `minute` OR `second`.
        DATA(of_time) = xsdbool( name = `hour` OR name = `minute` OR name = `second` ).
        IF first-kind <> 'F' OR ( kind <> `Z` AND kind <> COND string( WHEN of_time = abap_true THEN `T` ELSE `D` ) ).
          RAISE EXCEPTION bad( |{ name } needs a { COND string( WHEN of_time = abap_true THEN `time` ELSE `date` ) } property| ).
        ENDIF.
        result-field-edm = `Edm.Int32`.
        result-text = |extract_{ name }( { sql_of( first ) } )|.
        IF name = `second` AND kind = `Z`.
          " with the decimals of the time stamp, which fractionalseconds gives
          result-text = whole_second( sql_of( first ) ).
        ENDIF.
      WHEN `date`.
        IF NOT ( kind = `Z` AND ( first-kind = 'F' OR first-kind = 'E' ) ).
          RAISE EXCEPTION bad( `date needs a date and time property` ).
        ENDIF.
        " the date as the number yyyymmdd, in UTC as the values are
        result-field-edm = `Edm.Date`.
        result-text = date_number( sql_of( first ) ).
      WHEN `time` OR `fractionalseconds` OR `totaloffsetminutes`.
        IF NOT ( kind = `Z` AND ( first-kind = 'F' OR first-kind = 'E' ) ).
          RAISE EXCEPTION bad( |{ name } needs a date and time property| ).
        ENDIF.
        DATA(moment) = sql_of( first ).
        CASE name.
          WHEN `time`.
            result-field-edm = `Edm.TimeOfDay`.
            result-text = time_number( moment ).
          WHEN `fractionalseconds`.
            result-field-edm = `Edm.Decimal`.
            result-text = |( cast( extract_second( { moment } ) as dec( 9, 7 ) ) - { whole_second( moment ) } )|.
          WHEN OTHERS.
            " all values are in UTC
            result-field-edm = `Edm.Int32`.
            result-text = |( 0 * extract_year( { moment } ) )|.
        ENDCASE.
      WHEN `round` OR `floor` OR `ceiling`.
        IF kind = `I`.
          result = first.
          RETURN.
        ELSEIF kind <> `P` AND kind <> `F`.
          RAISE EXCEPTION bad( |{ name } needs a number| ).
        ENDIF.
        result-field-edm = COND #( WHEN kind = `F` THEN `Edm.Double` ELSE `Edm.Decimal` ).
        " ROUND is rejected in dynamic SQL, and a cast cuts off: halves away from zero, as OData does
        DATA(number) = sql_of( first ).
        IF kind = `F`.
          " floor and ceil take no floating point number; beyond 17 digits the request fails
          number = |cast( { number } as dec( 29, 12 ) )|.
        ENDIF.
        DATA(half) = `cast( '0.5' as dec( 2, 1 ) )`.
        result-text = SWITCH #( name
                        WHEN `round` THEN |case when { number } >= 0 then floor( { number } + { half } ) else ceil( { number } - { half } ) end|
                        WHEN `floor` THEN |floor( { number } )|
                        ELSE |ceil( { number } )| ).
        IF kind = `F`.
          result-text = |cast( { result-text } as fltp )|.
        ENDIF.
      WHEN `cast`.
        DATA(sql_type) = SWITCH string( type_name
                           WHEN `Edm.Int16` OR `Edm.Int32` THEN `int4`
                           WHEN `Edm.Int64` THEN `int8`
                           WHEN `Edm.Decimal` THEN `dec( 31, 6 )`
                           WHEN `Edm.Double` THEN `fltp`
                           WHEN `Edm.String` THEN `char( 40 )` ).
        IF type_name = `Edm.String` AND kind CA `SDTZBP`.
          result-text = text_of( first ).
          RETURN.
        ENDIF.
        " known gap: numbers can be cast to numbers, and all but floating point numbers, GUIDs and bytes to text;
        " other casts are 501
        IF sql_type IS INITIAL OR NOT ( kind = `I` OR ( type_name <> `Edm.String` AND ( kind = `P` OR kind = `F` ) ) ).
          RAISE EXCEPTION unsupported( |cast from { first-field-edm } to { type_name } is not implemented| ).
        ENDIF.
        result-field-edm = type_name.
        result-text = |cast( { sql_of( first ) } as { sql_type } )|.
    ENDCASE.
  ENDMETHOD.


  METHOD quoted.
    result = COND #( WHEN embedded = abap_true THEN cl_abap_dyn_prg=>quote( text ) ELSE cl_abap_dyn_prg=>quote_str( text ) ).
  ENDMETHOD.


  METHOD text_of.
    DATA(kind) = category( operand ).
    IF operand-kind <> 'F' AND operand-kind <> 'E'.
      " a literal is a text already
      result = quoted( operand-text ).
      RETURN.
    ENDIF.
    DATA(value) = sql_of( operand ).
    " an expression of a date or time is the number yyyymmdd or hhmmss
    DATA(date) = COND string( WHEN kind = `D` AND operand-kind = 'E' THEN value ELSE date_number( value ) ).
    DATA(time) = COND string( WHEN kind = `T` AND operand-kind = 'E' THEN value ELSE time_number( value ) ).
    date = |lpad( cast( cast( { date } as int4 ) as char( 11 ) ), 8, '0' )|.
    time = |lpad( cast( cast( { time } as int4 ) as char( 11 ) ), 6, '0' )|.
    date = |concat( concat( concat( substring( { date }, 1, 4 ), '-' ), concat( substring( { date }, 5, 2 ), '-' ) ), substring( { date }, 7, 2 ) )|.
    time = |concat( concat( concat( substring( { time }, 1, 2 ), ':' ), concat( substring( { time }, 3, 2 ), ':' ) ), substring( { time }, 5, 2 ) )|.
    result = SWITCH #( kind
               WHEN `D` THEN date
               WHEN `T` THEN time
               WHEN `Z` THEN |concat( concat( { date }, 'T' ), concat( { time }, 'Z' ) )|
               WHEN `B` THEN |case when { value } = 'X' then 'true' else 'false' end|
               WHEN `P` THEN |cast( { value } as char( 40 ) )|
               ELSE value ).
  ENDMETHOD.


  METHOD whole_second.
    result = |floor( cast( extract_second( { value } ) as dec( 9, 7 ) ) )|.
  ENDMETHOD.


  METHOD time_number.
    " the seconds of a time stamp have decimals
    result = |( extract_hour( { value } ) * 10000 + extract_minute( { value } ) * 100 + { whole_second( value ) } )|.
  ENDMETHOD.


  METHOD branch_values.
    CLEAR: edm, texts, hops.
    DATA(category) = ``.
    LOOP AT values INTO DATA(value) WHERE kind <> '0'.
      DATA(own) = category( value ).
      IF own IS INITIAL OR own = `T`.
        RAISE EXCEPTION unsupported( |{ name }: a value of this type is not implemented| ).
      ENDIF.
      IF category IS INITIAL OR category = own.
        category = own.
      ELSEIF category CO `IPF` AND own CO `IPF`.
        category = COND #( WHEN category = `F` OR own = `F` THEN `F` ELSE `P` ).
      ELSE.
        RAISE EXCEPTION bad( |{ name }: all values must have the same type| ).
      ENDIF.
    ENDLOOP.
    IF category IS INITIAL.
      RAISE EXCEPTION bad( |{ name } needs a value other than null| ).
    ENDIF.
    edm = SWITCH #( category WHEN `I` THEN `Edm.Int64` WHEN `P` THEN `Edm.Decimal` WHEN `F` THEN `Edm.Double` WHEN `S` THEN `Edm.String`
                             WHEN `D` THEN `Edm.Date` WHEN `Z` THEN `Edm.DateTimeOffset` WHEN `B` THEN `Edm.Boolean` ).
    LOOP AT values INTO value.
      APPEND LINES OF value-hops TO hops.
      DATA(text) = ``.
      IF value-kind = '0'.
        APPEND text TO texts.
        CONTINUE.
      ENDIF.
      CASE category.
        WHEN `I`.
          text = |cast( { sql_of( value ) } as int8 )|.
        WHEN `P`.
          text = |cast( { sql_of( value ) } as dec( 31, 6 ) )|.
        WHEN `F`.
          text = COND #( WHEN value-kind = 'N' THEN sql_of( operand = value float = abap_true ) ELSE |cast( { sql_of( value ) } as fltp )| ).
        WHEN `D`.
          " an expression of a date is the number yyyymmdd
          text = COND #( WHEN value-kind = 'D' THEN replace( val = value-text sub = `-` with = `` occ = 0 )
                         WHEN value-kind = 'F' THEN date_number( sql_of( value ) )
                         ELSE value-text ).
        WHEN `B`.
          text = COND #( WHEN value-kind <> 'B' THEN sql_of( value ) WHEN value-text = `true` THEN `'X'` ELSE `' '` ).
        WHEN OTHERS.
          text = sql_of( value ).
      ENDCASE.
      APPEND text TO texts.
    ENDLOOP.
  ENDMETHOD.


  METHOD case_function.
    DATA conditions TYPE string_table.
    DATA values TYPE ty_operands.
    " inside an expression a condition takes no string and no host variable
    DATA(outer) = embedded.
    embedded = abap_true.
    aliased = abap_true.
    DO.
      " the colon may stick to the last word of the condition and to the first of the value: cut it out
      DATA(depth) = 0.
      LOOP AT tokens INTO DATA(token) FROM position + 1.
        DATA(at) = sy-tabix.
        IF token-kind = '('.
          depth = depth + 1.
        ELSEIF token-kind = ')' OR ( token-kind = ',' AND depth = 0 ).
          depth = depth - 1.
          IF depth < 0.
            EXIT.
          ENDIF.
        ELSEIF token-kind = 'W' AND depth = 0 AND find( val = token-text sub = `:` ) >= 0
            AND NOT matches( val = token-text pcre = `(\d{4}-\d{2}-\d{2}T)?\d{2}:\d{2}(:\d{2}(\.\d+)?)?Z?` ).
          FIND FIRST OCCURRENCE OF PCRE `^((?:\d{4}-\d{2}-\d{2}T)?\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?Z?|[^:]*):(.*)$` IN token-text
            SUBMATCHES DATA(before) DATA(behind).
          DELETE tokens INDEX at.
          IF behind IS NOT INITIAL.
            INSERT VALUE #( kind = 'W' text = behind ) INTO tokens INDEX at.
          ENDIF.
          INSERT VALUE #( kind = ':' text = `:` ) INTO tokens INDEX at.
          IF before IS NOT INITIAL.
            INSERT VALUE #( kind = 'W' text = before ) INTO tokens INDEX at.
          ENDIF.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF is_word( `true` ) AND tokens[ nmin( val1 = position + 2 val2 = lines( tokens ) ) ]-kind = ':'.
        next( ).
        APPEND `` TO conditions.
      ELSE.
        DATA(inside) = in_case.
        in_case = abap_true.
        APPEND or_expr( 1 ) TO conditions.
        in_case = inside.
      ENDIF.
      expect( ':' ).
      APPEND operand( ) TO values.
      IF peek( )-kind <> ','.
        EXIT.
      ENDIF.
      next( ).
    ENDDO.
    expect( ')' ).
    embedded = outer.
    branch_values( EXPORTING values = values name = `case` IMPORTING edm = result-field-edm texts = DATA(texts) hops = result-hops ).
    result-kind = 'E'.
    LOOP AT conditions INTO DATA(condition).
      DATA(text) = COND string( WHEN texts[ sy-tabix ] IS INITIAL THEN `null` ELSE texts[ sy-tabix ] ).
      IF condition IS INITIAL.
        result-text = COND #( WHEN result-text IS INITIAL THEN text ELSE |{ result-text } else { text }| ).
        EXIT.
      ENDIF.
      result-text = |{ result-text }{ COND string( WHEN result-text IS NOT INITIAL THEN ` ` ) }when { condition } then { text }|.
    ENDLOOP.
    IF conditions[ 1 ] IS NOT INITIAL.
      result-text = |( case { result-text } end )|.
    ENDIF.
  ENDMETHOD.


  METHOD date_number.
    result = |( extract_year( { value } ) * 10000 + extract_month( { value } ) * 100 + extract_day( { value } ) )|.
  ENDMETHOD.


  METHOD category.
    IF operand-kind = 'S'.
      result = `S`.
    ELSEIF operand-kind = 'N'.
      result = COND #( WHEN find( val = operand-text sub = `.` ) < 0 THEN `I` ELSE `P` ).
    ELSEIF operand-kind = 'D' OR operand-kind = 'T' OR operand-kind = 'Z' OR operand-kind = 'B'.
      result = operand-kind.
    ELSEIF operand-kind = 'F' OR operand-kind = 'E'.
      result = SWITCH #( operand-field-edm
                 WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64` THEN `I`
                 WHEN `Edm.Decimal` THEN `P`
                 WHEN `Edm.Double` OR `Edm.Single` THEN `F`
                 WHEN `Edm.String` THEN `S`
                 WHEN `Edm.Date` THEN `D`
                 WHEN `Edm.TimeOfDay` THEN `T`
                 WHEN `Edm.DateTimeOffset` THEN `Z`
                 WHEN `Edm.Boolean` THEN `B` ).
    ENDIF.
  ENDMETHOD.


  METHOD sql_of.
    CASE operand-kind.
      WHEN 'E'.
        result = operand-text.
      WHEN 'F'.
        " an expression reads the entity of the request as p
        aliased = abap_true.
        DATA(name) = COND string( WHEN operand-qual IS NOT INITIAL THEN operand-qual ELSE `p~` ) && operand-field-name.
        result = SWITCH #( operand-fn
                   WHEN `tolower` THEN |lower( { name } )|
                   WHEN `toupper` THEN |upper( { name } )|
                   ELSE name ).
      WHEN 'S'.
        " a character literal: the SQL functions take no string. It loses trailing blanks, so those
        " are added by concat_with_space (see function)
        result = cl_abap_dyn_prg=>quote( operand-text ).
      WHEN 'N'.
        DATA(point) = find( val = operand-text sub = `.` ).
        IF float = abap_true.
          result = |cast( '{ operand-text }' as fltp )|.
        ELSEIF point >= 0.
          result = |cast( '{ operand-text }' as dec( 31, { nmin( val1 = strlen( operand-text ) - point - 1 val2 = 14 ) } ) )|.
        ELSEIF substring( val = operand-text len = 1 ) = `-`.
          result = |( 0 - { substring( val = operand-text off = 1 ) } )|.
        ELSE.
          result = operand-text.
        ENDIF.
      WHEN OTHERS.
        RAISE EXCEPTION unsupported( `This value is not implemented in an expression` ).
    ENDCASE.
  ENDMETHOD.


  METHOD arithmetic.
    DATA(first) = category( left ).
    DATA(second) = category( right ).
    IF left-kind = 'C' OR right-kind = 'C'.
      " known gap: ABAP SQL takes no sub-select inside an expression
      RAISE EXCEPTION unsupported( `Arithmetic with $count is not implemented` ).
    ENDIF.
    IF NOT ( first = `I` OR first = `P` OR first = `F` ) OR NOT ( second = `I` OR second = `P` OR second = `F` ).
      " known gap: no date or duration arithmetic
      RAISE EXCEPTION bad( |{ op } needs two numbers| ).
    ENDIF.
    DATA(type) = COND string( WHEN first = `F` OR second = `F` THEN `F`
                              WHEN first = `P` OR second = `P` THEN `P`
                              ELSE `I` ).
    DATA(float) = xsdbool( type = `F` ).
    DATA(a) = sql_of( operand = left float = float ).
    DATA(b) = sql_of( operand = right float = float ).
    result = VALUE #( kind      = 'E'
                      field-edm = SWITCH #( type WHEN `I` THEN `Edm.Int64` WHEN `P` THEN `Edm.Decimal` ELSE `Edm.Double` )
                      hops      = VALUE #( ( LINES OF left-hops ) ( LINES OF right-hops ) ) ).
    CASE op.
      WHEN `add`.
        result-text = |( { a } + { b } )|.
      WHEN `sub`.
        result-text = |( { a } - { b } )|.
      WHEN `mul`.
        result-text = |( { a } * { b } )|.
      WHEN `mod`.
        IF type <> `I`.
          RAISE EXCEPTION bad( `mod needs two whole numbers` ).
        ENDIF.
        result-text = |mod( { a }, { b } )|.
      WHEN `div` OR `divby`.
        IF float = abap_true.
          result-text = |( { a } / { b } )|.
        ELSEIF type = `I` AND op = `div`.
          result-text = |div( { a }, { b } )|.
        ELSE.
          result-field-edm = `Edm.Decimal`.
          result-text = |division( { a }, { b }, 6 )|.
        ENDIF.
    ENDCASE.
  ENDMETHOD.


  METHOD compare_expression.
    " the expression goes to the left
    IF left-kind <> 'E'.
      result = compare_expression( left  = right
                                   op    = SWITCH #( op WHEN `>` THEN `<` WHEN `>=` THEN `<=` WHEN `<` THEN `>` WHEN `<=` THEN `>=` ELSE op )
                                   right = left ).
      RETURN.
    ENDIF.
    DATA(type) = category( left ).
    DATA(other) = category( right ).
    DATA(condition) = ``.
    IF right-kind = '0' OR right-kind = 'C'.
      RAISE EXCEPTION unsupported( `Comparing an expression with null or $count is not implemented` ).
    ENDIF.
    CASE type.
      WHEN `I` OR `P` OR `F`.
        IF NOT ( other = `I` OR other = `P` OR other = `F` ).
          RAISE EXCEPTION bad( `A number is compared with a number` ).
        ENDIF.
        IF right-kind = 'N' AND other = `I`.
          condition = |{ left-text } { op } { right-text }|.
        ELSEIF right-kind = 'N' AND embedded = abap_true.
          condition = |( { left-text } ) - { sql_of( right ) } { op } 0|.
        ELSEIF right-kind = 'N'.
          IF lines( numbers ) >= max_stamps.
            RAISE EXCEPTION bad( |At most { max_stamps } numbers with decimals are possible| ).
          ENDIF.
          APPEND CONV decfloat34( right-text ) TO numbers.
          condition = |{ left-text } { op } @d{ lines( numbers ) }|.
        ELSE.
          " a column or an expression cannot stand on the right: move it to the left
          condition = |( { left-text } ) - ( { sql_of( right ) } ) { op } 0|.
        ENDIF.
      WHEN `S`.
        IF right-kind = 'S'.
          condition = |{ left-text } { op } { quoted( right-text ) }|.
        ELSEIF ( right-kind = 'F' OR right-kind = 'E' ) AND other = `S`.
          condition = |{ left-text } { op } { sql_of( right ) }|.
        ELSE.
          RAISE EXCEPTION bad( `A text is compared with a text` ).
        ENDIF.
      WHEN `D`.
        IF right-kind = 'D'.
          " checked as any date literal is
          literal( operand = right field = VALUE #( edm = `Edm.Date` prop = `date()` ) ).
          condition = |{ left-text } { op } { replace( val = right-text sub = `-` with = `` occ = 0 ) }|.
        ELSEIF right-kind = 'E' AND other = `D`.
          condition = |( { left-text } ) - ( { right-text } ) { op } 0|.
        ELSEIF right-kind = 'F' AND other = `D`.
          condition = |( { left-text } ) - ( { date_number( sql_of( right ) ) } ) { op } 0|.
        ELSE.
          RAISE EXCEPTION bad( `A date is compared with a date` ).
        ENDIF.
      WHEN `T`.
        " as the number hhmmss
        IF right-kind = 'T'.
          DATA(clock) = replace( val = replace( val = literal( operand = right field = VALUE #( edm = `Edm.TimeOfDay` prop = `time()` ) )
                                                sub = `'` with = `` occ = 0 )
                                 pcre = `^0+(?=\d)` with = `` ).
          condition = |{ left-text } { op } { clock }|.
        ELSEIF right-kind = 'E' AND other = `T`.
          condition = |( { left-text } ) - ( { right-text } ) { op } 0|.
        ELSEIF right-kind = 'F' AND other = `T`.
          condition = |( { left-text } ) - ( { time_number( sql_of( right ) ) } ) { op } 0|.
        ELSE.
          RAISE EXCEPTION bad( `A time is compared with a time` ).
        ENDIF.
      WHEN `Z`.
        IF right-kind = 'Z'.
          condition = |{ left-text } { op } { literal( operand = right field = VALUE #( edm = `Edm.DateTimeOffset` prop = `now()` ) ) }|.
        ELSEIF right-kind = 'F' AND other = `Z`.
          condition = |{ left-text } { op } { sql_of( right ) }|.
        ELSE.
          RAISE EXCEPTION bad( `A date and time is compared with a date and time` ).
        ENDIF.
      WHEN `B`.
        IF right-kind <> 'B' OR ( op <> `=` AND op <> `<>` ).
          RAISE EXCEPTION bad( `A Boolean expression is compared with true or false, with eq or ne` ).
        ENDIF.
        condition = |{ left-text } { op } { COND string( WHEN right-text = `true` THEN `'X'` ELSE `' '` ) }|.
      WHEN OTHERS.
        RAISE EXCEPTION unsupported( `Comparing this expression is not implemented` ).
    ENDCASE.
    result = wrap_via( left = left right = right condition = condition ).
  ENDMETHOD.


  METHOD compute.
    IF strlen( text ) > 4096.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$compute is longer than 4096 characters` ).
    ENDIF.
    DATA(parser) = NEW zcl_acap_filter( entity = entity service = service ).
    parser->embedded = abap_true.
    parser->empty_is_null = empty_is_null.
    parser->tokenize( text ).
    DO.
      IF lines( result ) >= 10.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$compute takes at most 10 expressions` ).
      ENDIF.
      " a comparison, not, or a text test before the next "as" makes a Boolean property
      DATA(is_condition) = abap_false.
      DATA(depth) = 0.
      " what stands inside case( ... ) makes its value no condition
      DATA(in_case) = 0.
      LOOP AT parser->tokens INTO DATA(token) FROM parser->position + 1.
        IF token-kind = '('.
          depth = depth + 1.
          IF in_case = 0 AND sy-tabix > 1.
            IF parser->tokens[ sy-tabix - 1 ]-kind = 'W' AND parser->tokens[ sy-tabix - 1 ]-text = `case`.
              in_case = depth.
            ENDIF.
          ENDIF.
        ELSEIF token-kind = ')'.
          depth = depth - 1.
          IF depth < in_case.
            in_case = 0.
          ENDIF.
        ELSEIF in_case > 0.
          CONTINUE.
        ELSEIF token-kind = 'W' AND token-text = `as` AND depth = 0.
          EXIT.
        ELSEIF token-kind = 'W' AND matches( val = token-text pcre = `eq|ne|gt|ge|lt|le|in|not|contains|startswith|endswith|isof` ).
          is_condition = abap_true.
        ENDIF.
      ENDLOOP.

      DATA(item) = VALUE zif_acap_url=>ty_computed( column = |cmp{ lines( result ) + 1 }| shown = abap_true ).
      IF is_condition = abap_true.
        DATA(condition) = parser->or_expr( 0 ).
        item-sql = |case when { condition } then 'X' else ' ' end|.
        item-edm = `Edm.Boolean`.
      ELSE.
        DATA(value) = parser->operand( ).
        IF value-hops IS NOT INITIAL OR value-kind = 'C'.
          " known gap: a path or $count in $compute would need a sub-select in the select list
          RAISE EXCEPTION parser->unsupported( `$compute over a navigation property is not implemented` ).
        ENDIF.
        DATA(type) = category( value ).
        item-edm = COND #( WHEN value-kind = 'E' OR value-kind = 'F' THEN value-field-edm
                           WHEN type = `S` THEN `Edm.String`
                           WHEN type = `I` THEN `Edm.Int64`
                           WHEN type = `P` THEN `Edm.Decimal` ).
        IF item-edm IS INITIAL OR item-edm = `Edm.TimeOfDay` OR item-edm = `Edm.Date` AND value-kind <> 'F' AND value-kind <> 'E'.
          RAISE EXCEPTION parser->unsupported( `This expression is not implemented in $compute` ).
        ENDIF.
        item-sql = parser->sql_of( value ).
        " date( ) gives the number yyyymmdd. A number cannot be cast to a date: count from a fixed day instead
        IF item-edm = `Edm.Date` AND value-kind = 'E'.
          item-sql = |add_days( add_months( cast( '20000101' as dats ), ( div( { item-sql }, 10000 ) - 2000 ) * 12 |
                  && |+ div( mod( { item-sql }, 10000 ), 100 ) - 1 ), mod( { item-sql }, 100 ) - 1 )|.
        ENDIF.
        " the column it is read into needs one known type
        item-sql = SWITCH #( item-edm
                     WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64` THEN |cast( { item-sql } as int8 )|
                     WHEN `Edm.Decimal` THEN |cast( { item-sql } as dec( 31, 6 ) )|
                     ELSE item-sql ).
      ENDIF.

      DATA(as) = parser->next( ).
      DATA(name) = parser->next( ).
      IF as-kind <> 'W' OR as-text <> `as` OR name-kind <> 'W' OR NOT matches( val = name-text pcre = `[A-Za-z_][A-Za-z0-9_]{0,59}` ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$compute is written as expression as name` ).
      ENDIF.
      IF line_exists( entity-fields[ prop = name-text ] ) OR line_exists( result[ name = name-text ] )
          OR line_exists( entity-collections[ name = name-text ] ) OR line_exists( entity-associations[ name = name-text ] ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$compute: the name { name-text } is taken| ).
      ENDIF.
      item-name = name-text.
      APPEND item TO result.
      " a later expression may use this one
      parser->computed = result.

      IF parser->position >= lines( parser->tokens ).
        EXIT.
      ENDIF.
      parser->expect( ',' ).
    ENDDO.
    IF parser->stamps IS NOT INITIAL OR parser->numbers IS NOT INITIAL.
      " known gap: a literal that needs a host variable cannot be used in the select list
      RAISE EXCEPTION parser->unsupported( `This literal is not implemented in $compute` ).
    ENDIF.
  ENDMETHOD.


  METHOD word_operand.
    READ TABLE computed INTO DATA(computed_item) WITH KEY name = word.
    IF sy-subrc = 0.
      " its columns are read from p
      aliased = abap_true.
      result = VALUE #( kind = 'E' text = computed_item-sql field-edm = computed_item-edm field-prop = word ).
      " a computed date is a date in SQL; comparisons work on the number yyyymmdd
      IF computed_item-edm = `Edm.Date`.
        result-text = date_number( computed_item-sql ).
      ENDIF.
      RETURN.
    ENDIF.
    IF matches( val = word pcre = `[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}` ).
      " a GUID is written without quotes, as in OData and CAP
      result = VALUE #( kind = 'G' text = word ).
    ELSEIF matches( val = word pcre = `-?[0-9]{1,30}(\.[0-9]{1,30})?` ).
      result = VALUE #( kind = 'N' text = word ).
    ELSEIF matches( val = word pcre = `[0-9]{4}-[0-9]{2}-[0-9]{2}` ).
      result = VALUE #( kind = 'D' text = word ).
    ELSEIF matches( val = word pcre = `[0-9]{2}:[0-9]{2}(:[0-9]{2})?` ).
      result = VALUE #( kind = 'T' text = word ).
    ELSEIF matches( val = word pcre = `[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2}(\.[0-9]{1,7})?)?Z` ).
      result = VALUE #( kind = 'Z' text = word ).
    ELSEIF word = `null`.
      result = VALUE #( kind = '0' ).
    ELSEIF word = `true` OR word = `false`.
      result = VALUE #( kind = 'B' text = word ).
    ELSEIF find( val = word sub = `/` ) > 0.
      result = path_operand( word ).
    ELSEIF matches( val = word pcre = `[A-Za-z_][A-Za-z0-9_]*` ).
      IF line_exists( entity-fields[ prop = word virtual = abap_true ] ).
        RAISE EXCEPTION bad( |$filter: { word } is a virtual property; it has no column to filter on| ).
      ENDIF.
      READ TABLE entity-fields INTO DATA(field) WITH KEY prop = word.
      IF sy-subrc <> 0.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: { entity-name } has no property { word }| ).
      ENDIF.
      result = VALUE #( kind = 'F' field = field ).
      " inside Tasks/$count($filter=...) the names are those of the child
      IF scopes[ 1 ]-alias <> `p`.
        result-qual = scopes[ 1 ]-alias && `~`.
      ENDIF.
    ELSE.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: '{ word }' is not a property or a value| ).
    ENDIF.
  ENDMETHOD.


  METHOD literal.
    DATA(wanted) = SWITCH string( field-edm
                     WHEN `Edm.String` THEN 'S'
                     WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64` OR `Edm.Decimal` OR `Edm.Double` THEN 'N'
                     WHEN `Edm.Date` THEN 'D'
                     WHEN `Edm.TimeOfDay` THEN 'T'
                     WHEN `Edm.DateTimeOffset` THEN 'Z'
                     WHEN `Edm.Guid` THEN 'G'
                     WHEN `Edm.Boolean` THEN 'B'
                     ELSE '' ).
    IF wanted IS INITIAL.
      " known gap: no literal for Edm.Binary in $filter (rare), so it stays 501
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 501
                                              code    = `NOT_IMPLEMENTED`
                                              message = |$filter on { field-prop } ({ field-edm }) is not implemented yet| ).
    ENDIF.
    " a GUID in quotes is accepted as well
    IF operand-kind <> wanted AND NOT ( wanted = 'G' AND operand-kind = 'S' ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request(
        message = |$filter: { field-prop } is { field-edm }; the value given does not fit| ).
    ENDIF.

    CASE field-edm.
      WHEN `Edm.Boolean`.
        " the column holds X for true and a space for false
        result = COND #( WHEN operand-text = `true` THEN `'X'` ELSE `' '` ).
      WHEN `Edm.Guid`.
        IF NOT matches( val = operand-text pcre = `[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: { field-prop } is a GUID like 1b2c3d4e-0000-4000-8000-123456789abc| ).
        ENDIF.
        result = quoted( to_upper( replace( val = operand-text sub = `-` with = `` occ = 0 ) ) ).
      WHEN `Edm.String`.
        IF field-type_kind = cl_abap_typedescr=>typekind_num AND NOT matches( val = operand-text pcre = `[0-9]*` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: { field-prop } holds digits only| ).
        ENDIF.
        result = quoted( operand-text ).
      WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
        IF NOT matches( val = operand-text pcre = `-?[0-9]{1,18}` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: { field-prop } is a whole number| ).
        ENDIF.
        result = operand-text.
      WHEN `Edm.Decimal` OR `Edm.Double`.
        " a number with decimals is not a valid literal of a dynamic condition: pass it as a host variable
        IF find( val = operand-text sub = `.` ) < 0.
          result = operand-text.
        ELSEIF embedded = abap_true.
          " converted for the column
          result = cl_abap_dyn_prg=>quote( operand-text ).
        ELSE.
          IF lines( numbers ) >= max_stamps.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request(
              message = |$filter: at most { max_stamps } numbers with decimals are possible| ).
          ENDIF.
          APPEND CONV decfloat34( operand-text ) TO numbers.
          result = |@d{ lines( numbers ) }|.
        ENDIF.
      WHEN `Edm.Date`.
        DATA(day) = replace( val = operand-text sub = `-` with = `` occ = 0 ).
        DATA(month) = CONV i( day+4(2) ).
        DATA(last_day) = 0.
        IF month >= 1 AND month <= 12 AND CONV i( day(4) ) >= 1.
          " the day before the first of the next month is the last day of this one
          DATA(first) = CONV d( day(6) && `01` ).
          DATA(following) = CONV d( first + 31 ).
          DATA month_end TYPE d.
          month_end = CONV d( following(6) && `01` ) - 1.
          last_day = CONV i( month_end+6(2) ).
        ENDIF.
        IF last_day = 0 OR CONV i( day+6(2) ) < 1 OR CONV i( day+6(2) ) > last_day.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: { operand-text } is not a date| ).
        ENDIF.
        result = quoted( day ).
      WHEN `Edm.TimeOfDay`.
        DATA(time) = replace( val = operand-text sub = `:` with = `` occ = 0 ).
        IF strlen( time ) = 4.
          time = time && `00`.
        ENDIF.
        IF CONV i( time(2) ) > 23 OR CONV i( time+2(2) ) > 59 OR CONV i( time+4(2) ) > 59.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: { operand-text } is not a time| ).
        ENDIF.
        result = quoted( time ).
      WHEN `Edm.DateTimeOffset`.
        IF lines( stamps ) >= max_stamps.
          RAISE EXCEPTION zcx_axp_http_error=>bad_request(
            message = |$filter: at most { max_stamps } date and time values are possible| ).
        ENDIF.
        DATA(stamp) = replace( val = replace( val = operand-text sub = `T` with = ` ` ) sub = `Z` with = `` ).
        IF strlen( stamp ) = 16.
          stamp = stamp && `:00`.
        ENDIF.
        IF find( val = stamp sub = `.` ) < 0.
          stamp = stamp && `.`.
        ENDIF.
        WHILE strlen( stamp ) < 27.
          stamp = stamp && `0`.
        ENDWHILE.
        TRY.
            APPEND CONV utclong( stamp ) TO stamps.
          CATCH cx_sy_conversion_error.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$filter: { operand-text } is not a date and time| ).
        ENDTRY.
        IF embedded = abap_true.
          DELETE stamps INDEX lines( stamps ).
          result = cl_abap_dyn_prg=>quote( stamp ).
          IF in_case = abap_true OR empty_is_null = abap_true.
            " compared with an expression, the literal has to bring its type; CONV above let digits and signs through only
            result = |utclong`{ replace( val = replace( val = stamp sub = ` ` with = `T` ) sub = `.` with = `,` ) }`|.
          ENDIF.
          RETURN.
        ENDIF.
        result = |@u{ lines( stamps ) }|.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
