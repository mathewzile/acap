"! What an entity is read from. Without fields of other entities and translated fields that is its table. Else
"! it is a common table expression that has every field as a plain column, so that conditions, sorting and
"! aggregation need not know where a field comes from: FROM( ) gives its name, and WITH( ) puts the
"! expressions a statement names in front of it
CLASS zcl_acap_source DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! The language of this request, from its Accept-Language header; initial: the default texts
    CLASS-METHODS set_language
      IMPORTING header TYPE string.

    "! The languages of an Accept-Language header, best first, lower case. Empty tags and * are left out
    CLASS-METHODS languages
      IMPORTING header        TYPE string
      RETURNING VALUE(result) TYPE string_table.

    "! Whether the user has drafts is looked up once: call this at the start of a request, and when drafts come or go
    CLASS-METHODS forget_drafts.

    "! True when the user has a draft whose root is stored in this draft table
    CLASS-METHODS has_drafts
      IMPORTING root_table    TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    "! The name to write behind FROM or JOIN
    CLASS-METHODS from
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string.

    "! The name to write behind FROM or JOIN for a query of its own
    CLASS-METHODS named
      IMPORTING query         TYPE string
      RETURNING VALUE(result) TYPE string.

    "! True when the SQL text names an expression of FROM( ): it can only be run by a WITH
    CLASS-METHODS needs_with
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    "! The text of a dynamic WITH: the expressions the statement names, then the statement
    CLASS-METHODS with
      IMPORTING statement     TYPE string
      RETURNING VALUE(result) TYPE string.

    "! The row that a read fills: the columns of the table, then the fields of other entities
    CLASS-METHODS row_type
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE REF TO cl_abap_structdescr.

    "! An empty standard table of these rows
    CLASS-METHODS table_of
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE REF TO data.

    "! True when the field has no value because there is no row of the other entity
    CLASS-METHODS is_missing
      IMPORTING field         TYPE zif_acap_model=>ty_field
                row           TYPE any
      RETURNING VALUE(result) TYPE abap_bool.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_expression,
        body TYPE string,
        name TYPE string,
      END OF ty_expression,
      BEGIN OF ty_row_type,
        id   TYPE string,
        type TYPE REF TO cl_abap_structdescr,
      END OF ty_row_type.

    "! The values of the column locale to look for, in this order: de-CH, de_CH, de
    CLASS-DATA locales TYPE string_table.
    "! The expressions of this session: the same body always has the same name
    CLASS-DATA expressions TYPE HASHED TABLE OF ty_expression WITH UNIQUE KEY body
                                WITH UNIQUE HASHED KEY by_name COMPONENTS name.
    CLASS-DATA row_types TYPE HASHED TABLE OF ty_row_type WITH UNIQUE KEY id.

    CLASS-METHODS body
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string.
    "! $user in an expression or condition of the declaration becomes the name of the user
    CLASS-METHODS for_user
      IMPORTING sql           TYPE string
      RETURNING VALUE(result) TYPE string.
    "! The type of the column of a calculated field
    CLASS-METHODS type_of
      IMPORTING field         TYPE zif_acap_model=>ty_field
      RETURNING VALUE(result) TYPE REF TO cl_abap_datadescr.
    "! The name of the expression with this body
    CLASS-METHODS name_of
      IMPORTING body          TYPE string
      RETURNING VALUE(result) TYPE string.
    TYPES:
      BEGIN OF ty_known_drafts,
        root_table TYPE string,
        found      TYPE abap_bool,
      END OF ty_known_drafts.
    CLASS-DATA known_drafts TYPE HASHED TABLE OF ty_known_drafts WITH UNIQUE KEY root_table.

    "! The same for a statement of the model that reads drafts: $user becomes the name of the user. A user without
    "! drafts reads active_sql
    CLASS-METHODS with_drafts
      IMPORTING sql           TYPE string
                active_sql    TYPE string
                root_table    TYPE string
      RETURNING VALUE(result) TYPE string.
    "! The names of the expressions a text uses, and before each those that it uses itself
    CLASS-METHODS needed_by
      IMPORTING text  TYPE string
      CHANGING  names TYPE string_table.
    "! The names of the expressions a text uses, each once
    CLASS-METHODS names_in
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE string_table.
ENDCLASS.



CLASS zcl_acap_source IMPLEMENTATION.

  METHOD set_language.
    CLEAR locales.
    " only the first language counts, as in CAP
    DATA(tags) = languages( header ).
    DATA(tag) = VALUE string( tags[ 1 ] OPTIONAL ).
    IF tag IS INITIAL.
      RETURN.
    ENDIF.
    SPLIT tag AT `-` INTO TABLE DATA(parts).
    DATA(written) = parts[ 1 ].
    LOOP AT parts INTO DATA(part) FROM 2.
      " as they are usually written: zh-Hans, de-CH
      written = |{ written }-{ SWITCH string( strlen( part )
                                 WHEN 2 THEN to_upper( part )
                                 WHEN 4 THEN to_upper( substring( val = part len = 1 ) ) && substring( val = part off = 1 )
                                 ELSE part ) }|.
    ENDLOOP.
    IF lines( parts ) > 1.
      locales = VALUE #( ( written ) ( replace( val = written sub = `-` with = `_` occ = 0 ) ) ).
    ENDIF.
    APPEND parts[ 1 ] TO locales.
  ENDMETHOD.


  METHOD languages.
    TYPES: BEGIN OF ty_tag,
             tag TYPE string,
             q   TYPE decfloat16,
             pos TYPE i,
           END OF ty_tag.
    DATA tags TYPE STANDARD TABLE OF ty_tag WITH EMPTY KEY.
    SPLIT header AT `,` INTO TABLE DATA(items).
    LOOP AT items INTO DATA(item).
      DATA(pos) = sy-tabix.
      DATA(tag) = to_lower( condense( substring_before( val = item && `;` sub = `;` ) ) ).
      IF tag IS INITIAL OR tag = `*` OR NOT matches( val = tag pcre = `[a-z]{1,8}([-_][a-z0-9]{1,8})*` ).
        CONTINUE.
      ENDIF.
      DATA(q) = CONV decfloat16( 1 ).
      DATA(param) = to_lower( condense( substring_after( val = item sub = `;` ) ) ).
      IF matches( val = param pcre = `q=[01](\.[0-9]{1,3})?` ).
        q = CONV decfloat16( substring_after( val = param sub = `q=` ) ).
      ENDIF.
      IF q > 0.
        APPEND VALUE #( tag = replace( val = tag sub = `_` with = `-` occ = 0 ) q = q pos = pos ) TO tags.
      ENDIF.
    ENDLOOP.
    SORT tags BY q DESCENDING pos ASCENDING.
    LOOP AT tags INTO DATA(entry).
      IF NOT line_exists( result[ table_line = entry-tag ] ).
        APPEND entry-tag TO result.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD from.
    IF entity-view-columns IS NOT INITIAL.
      result = name_of( body( entity ) ).
    ELSEIF entity-draft-sql IS NOT INITIAL.
      result = with_drafts( sql = entity-draft-sql active_sql = entity-draft-active_sql root_table = entity-draft-root_table ).
    ELSE.
      result = to_upper( entity-source ).
    ENDIF.
  ENDMETHOD.


  METHOD named.
    result = name_of( query ).
  ENDMETHOD.


  METHOD name_of.
    READ TABLE expressions INTO DATA(expression) WITH TABLE KEY body = body.
    IF sy-subrc <> 0.
      expression = VALUE #( body = body name = |+e{ lines( expressions ) + 1 }| ).
      INSERT expression INTO TABLE expressions.
    ENDIF.
    result = expression-name.
  ENDMETHOD.


  METHOD forget_drafts.
    CLEAR known_drafts.
  ENDMETHOD.


  METHOD has_drafts.
    READ TABLE known_drafts INTO DATA(known) WITH TABLE KEY root_table = root_table.
    IF sy-subrc <> 0.
      DATA(table) = CONV zacap_draft_adm-root_table( to_upper( root_table ) ).
      DATA(user) = cl_abap_context_info=>get_user_technical_name( ).
      SELECT SINGLE @abap_true FROM zacap_draft_adm WHERE root_table = @table AND created_by = @user INTO @known-found.
      known-root_table = root_table.
      INSERT known INTO TABLE known_drafts.
    ENDIF.
    result = known-found.
  ENDMETHOD.


  METHOD with_drafts.
    DATA(needed) = COND string( WHEN active_sql IS INITIAL OR has_drafts( root_table ) = abap_true THEN sql ELSE active_sql ).
    result = name_of( replace( val  = needed
                               sub  = `$user`
                               with = cl_abap_dyn_prg=>quote( |{ cl_abap_context_info=>get_user_technical_name( ) }| )
                               occ  = 0 ) ).
  ENDMETHOD.


  METHOD body.
    DATA joins TYPE string_table.
    DATA columns TYPE string_table.
    LOOP AT entity-view-joins INTO DATA(join).
      " one join for a row of another entity, one for each language of a translation
      DATA(wanted) = COND string_table( WHEN join-locale_length = 0 THEN VALUE #( ( `` ) )
                                        ELSE VALUE #( FOR one IN locales ( one ) ) ).
      LOOP AT wanted INTO DATA(locale).
        IF strlen( locale ) > join-locale_length.
          CONTINUE.
        ENDIF.
        DATA(alias) = join-alias && COND string( WHEN locale IS NOT INITIAL THEN |_{ sy-tabix }| ).
        " many to one: the database may leave the join out when no column of it is needed
        DATA(source) = COND string( WHEN join-sql IS INITIAL THEN join-source
                                     ELSE with_drafts( sql = join-sql active_sql = join-active_sql root_table = join-root_table ) ).
        DATA(text) = |LEFT OUTER { COND string( WHEN join-many = abap_false THEN `MANY TO ONE ` ) }JOIN { source } AS { alias } ON |.
        LOOP AT join-links INTO DATA(link).
          text = text && COND string( WHEN sy-tabix > 1 THEN ` AND ` )
              && |{ alias }~{ link-child_field } = { join-parent }~{ link-parent_field }|.
        ENDLOOP.
        IF locale IS NOT INITIAL.
          text = |{ text } AND { alias }~locale = { cl_abap_dyn_prg=>quote( locale ) }|.
        ENDIF.
        APPEND text TO joins.
      ENDLOOP.
    ENDLOOP.

    LOOP AT entity-view-columns INTO DATA(column).
      DATA(value) = COND string( WHEN column-expression IS INITIAL THEN |{ column-alias }~{ column-column }|
                                 ELSE for_user( column-expression ) ).
      IF column-is_missing = abap_true.
        value = |case when { value } is null then 'X' else ' ' end|.
      ELSEIF column-text_alias IS NOT INITIAL.
        DATA(texts) = VALUE string_table( ).
        DATA(length) = entity-view-joins[ alias = column-text_alias ]-locale_length.
        LOOP AT locales INTO locale.
          IF strlen( locale ) <= length.
            APPEND |{ column-text_alias }_{ sy-tabix }~{ column-text_column }| TO texts.
          ENDIF.
        ENDLOOP.
        IF texts IS NOT INITIAL.
          value = |coalesce( { concat_lines_of( table = texts sep = `, ` ) }, { value } )|.
        ENDIF.
      ENDIF.
      APPEND |{ value } AS { column-name }| TO columns.
    ENDLOOP.
    DATA(base) = COND string( WHEN entity-draft-sql IS INITIAL THEN to_upper( entity-source )
                              ELSE with_drafts( sql        = entity-draft-sql
                                                active_sql = entity-draft-active_sql
                                                root_table = entity-draft-root_table ) ).
    result = |SELECT { concat_lines_of( table = columns sep = `, ` ) } FROM { base } AS p |
          && concat_lines_of( table = joins sep = ` ` )
          && COND string( WHEN entity-view-condition IS NOT INITIAL THEN | WHERE { for_user( entity-view-condition ) }| ).
  ENDMETHOD.


  METHOD for_user.
    DATA(literal) = |'{ zcl_acap_cql=>user_literal }'|.
    result = sql.
    IF find( val = sql sub = literal ) >= 0.
      result = replace( val = sql sub = literal with = cl_abap_dyn_prg=>quote( |{ cl_abap_context_info=>get_user_technical_name( ) }| ) occ = 0 ).
    ENDIF.
  ENDMETHOD.


  METHOD names_in.
    IF expressions IS INITIAL OR find( val = text sub = `+e` ) < 0.
      RETURN.
    ENDIF.
    " what a client sent is in quotes
    DATA(bare) = replace( val = text pcre = `'[^']*'` with = `` occ = 0 ).
    FIND ALL OCCURRENCES OF PCRE `\+e\d+` IN bare RESULTS DATA(found).
    LOOP AT found INTO DATA(hit).
      DATA(name) = substring( val = bare off = hit-offset len = hit-length ).
      IF NOT line_exists( result[ table_line = name ] ).
        APPEND name TO result.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD needs_with.
    result = xsdbool( names_in( text ) IS NOT INITIAL ).
  ENDMETHOD.


  METHOD needed_by.
    LOOP AT names_in( text ) INTO DATA(name).
      IF line_exists( names[ table_line = name ] ).
        CONTINUE.
      ENDIF.
      needed_by( EXPORTING text = expressions[ KEY by_name name = name ]-body CHANGING names = names ).
      APPEND name TO names.
    ENDLOOP.
  ENDMETHOD.


  METHOD with.
    " the database refuses an expression that is not used
    DATA names TYPE string_table.
    needed_by( EXPORTING text = statement CHANGING names = names ).
    LOOP AT names INTO DATA(name).
      result = |{ result }{ COND string( WHEN result IS NOT INITIAL THEN `, ` ) }{ name } AS ( |
            && |{ expressions[ KEY by_name name = name ]-body } )|.
    ENDLOOP.
    " a statement that brings expressions of its own starts with a plus
    result = result && COND string( WHEN result IS INITIAL THEN `` WHEN substring( val = statement len = 1 ) = `+` THEN `, ` ELSE ` ` )
          && statement.
  ENDMETHOD.


  METHOD row_type.
    DATA(paths) = VALUE zif_acap_model=>ty_fields( FOR field IN entity-fields WHERE ( path IS NOT INITIAL ) ( field ) ).
    IF paths IS INITIAL AND entity-draft-sql IS INITIAL.
      result = CAST #( cl_abap_typedescr=>describe_by_name( to_upper( entity-source ) ) ).
      RETURN.
    ENDIF.
    DATA(id) = entity-source && entity-draft-sql.
    LOOP AT paths INTO DATA(path).
      id = |{ id } { path-name }:{ path-origin }.{ path-origin_field }.{ path-missing }.{ path-edm }.{ path-length }.{ path-decimals }|.
    ENDLOOP.
    READ TABLE row_types INTO DATA(known) WITH TABLE KEY id = id.
    IF sy-subrc = 0.
      result = known-type.
      RETURN.
    ENDIF.
    DATA(table) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_name( to_upper( entity-source ) ) ).
    DATA(components) = table->get_components( ).
    LOOP AT paths INTO path.
      IF path-path = `=`.
        APPEND VALUE #( name = to_upper( path-name ) type = type_of( path ) ) TO components.
      ELSE.
        DATA(origin) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_name( to_upper( path-origin ) ) ).
        APPEND VALUE #( name = to_upper( path-name )
                        type = CAST #( origin->get_component_type( to_upper( path-origin_field ) ) ) ) TO components.
      ENDIF.
      IF path-missing IS NOT INITIAL AND NOT line_exists( components[ name = to_upper( path-missing ) ] ).
        APPEND VALUE #( name = to_upper( path-missing ) type = cl_abap_elemdescr=>get_c( 1 ) ) TO components.
      ENDIF.
    ENDLOOP.
    " what drafts add: flags, the id of the draft, and copies of columns
    IF entity-draft-sql IS NOT INITIAL.
      LOOP AT VALUE zif_acap_model=>ty_fields( ( LINES OF entity-fields ) ( LINES OF entity-hidden ) ) INTO DATA(added)
          WHERE of_draft = abap_true AND virtual = abap_false.
        IF line_exists( components[ name = to_upper( added-name ) ] ).
          CONTINUE.
        ENDIF.
        DATA type TYPE REF TO cl_abap_datadescr.
        IF added-origin_field IS NOT INITIAL.
          type = table->get_component_type( to_upper( added-origin_field ) ).
        ELSEIF added-edm = `Edm.Guid`.
          type = cl_abap_elemdescr=>get_x( 16 ).
        ELSE.
          type = cl_abap_elemdescr=>get_c( 1 ).
        ENDIF.
        APPEND VALUE #( name = to_upper( added-name ) type = type ) TO components.
      ENDLOOP.
    ENDIF.
    result = cl_abap_structdescr=>create( components ).
    INSERT VALUE #( id = id type = result ) INTO TABLE row_types.
  ENDMETHOD.


  METHOD type_of.
    result = SWITCH #( field-type_kind
      WHEN cl_abap_typedescr=>typekind_int8 THEN cl_abap_elemdescr=>get_int8( )
      WHEN cl_abap_typedescr=>typekind_packed THEN cl_abap_elemdescr=>get_p( p_length = 16 p_decimals = field-decimals )
      WHEN cl_abap_typedescr=>typekind_float THEN cl_abap_elemdescr=>get_f( )
      WHEN cl_abap_typedescr=>typekind_date THEN cl_abap_elemdescr=>get_d( )
      WHEN cl_abap_typedescr=>typekind_utclong THEN cl_abap_elemdescr=>get_utclong( )
      WHEN cl_abap_typedescr=>typekind_hex THEN cl_abap_elemdescr=>get_x( field-length )
      ELSE cl_abap_elemdescr=>get_c( field-length ) ).
  ENDMETHOD.


  METHOD table_of.
    DATA(table) = cl_abap_tabledescr=>create( row_type( entity ) ).
    CREATE DATA result TYPE HANDLE table.
  ENDMETHOD.


  METHOD is_missing.
    IF field-missing IS INITIAL.
      RETURN.
    ENDIF.
    ASSIGN COMPONENT field-missing OF STRUCTURE row TO FIELD-SYMBOL(<flag>).
    result = xsdbool( sy-subrc = 0 AND <flag> = 'X' ).
  ENDMETHOD.

ENDCLASS.
