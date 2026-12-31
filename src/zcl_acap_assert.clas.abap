"! @assert: (case when ... then 'message' end): the database evaluates it on the rows as they are stored, with one
"! statement for all checks and all written rows of an entity. A row that is fine is not returned.
"! The statement reads a view of the entity: its keys and one column for the message of each check. What exists asks for
"! is a table of its own, the link fields of the children that meet the condition, which is joined: ABAP SQL takes no
"! sub-select in a case expression
CLASS zcl_acap_assert DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_finding,
        entity  TYPE string,
        "! The keys, and the fields that link to the parent; a structure of the table of the entity
        row     TYPE REF TO data,
        "! The property the check is written at
        target  TYPE string,
        message TYPE string,
        "! The fields the check looks at, in small letters
        fields  TYPE string_table,
        "! It looks at other entities too
        reaches TYPE abap_bool,
      END OF ty_finding,
      ty_findings TYPE STANDARD TABLE OF ty_finding WITH EMPTY KEY.

    CONSTANTS:
      "! The code of these errors
      code      TYPE string VALUE `ASSERTION_FAILED`,
      "! Most rows with an error that are reported
      most_rows TYPE i VALUE 100.

    "! Every @assert of the service can be turned into SQL
    CLASS-METHODS check
      IMPORTING service TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.

    "! What is wrong with these rows. where: an ABAP SQL condition on the keys and link fields
    CLASS-METHODS failures
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                where         TYPE string
      RETURNING VALUE(result) TYPE ty_findings
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    "! The entity with the view that has the messages in the columns zf1, zf2, ...
    CLASS-METHODS readable
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_entity
      RAISING   zcx_acap_declaration.

    "! The SQL of an expression or condition; what it needs is joined to the view
    CLASS-METHODS to_sql
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                text          TYPE string
                uses          TYPE string_table
                assert        TYPE zif_acap_model=>ty_assert
                is_condition  TYPE abap_bool
      CHANGING  view          TYPE zif_acap_model=>ty_view
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.

    "! Joins the children that exists asks for. Returns a column that is not null when there is one
    CLASS-METHODS join_existing
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                existence     TYPE zif_acap_model=>ty_existence
                assert        TYPE zif_acap_model=>ty_assert
      CHANGING  view          TYPE zif_acap_model=>ty_view
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.
ENDCLASS.



CLASS zcl_acap_assert IMPLEMENTATION.

  METHOD check.
    LOOP AT service-entities INTO DATA(entity) WHERE asserts IS NOT INITIAL.
      readable( service = service entity = entity ).
    ENDLOOP.
  ENDMETHOD.


  METHOD readable.
    DATA(view) = VALUE zif_acap_model=>ty_view( ).
    DATA(names) = entity-keys.
    LOOP AT service-entities INTO DATA(parent).
      LOOP AT parent-compositions INTO DATA(composition) WHERE target = entity-name.
        LOOP AT composition-links INTO DATA(link).
          IF NOT line_exists( names[ table_line = link-child_field ] ).
            APPEND link-child_field TO names.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
    ENDLOOP.
    DATA(uuid) = to_lower( zcl_acap_draft_model=>uuid ).
    LOOP AT entity-fields INTO DATA(field).
      IF to_lower( field-name ) = uuid AND NOT line_exists( names[ table_line = field-name ] ).
        APPEND field-name TO names.
      ENDIF.
    ENDLOOP.
    DATA(columns) = VALUE zif_acap_model=>ty_view_columns( FOR name IN names ( name = name alias = `p` column = name ) ).
    LOOP AT entity-asserts INTO DATA(assert).
      DATA(number) = sy-tabix.
      APPEND VALUE #( name       = |zf{ number }|
                      expression = to_sql( EXPORTING service      = service
                                                     entity       = entity
                                                     text         = assert-text
                                                     uses         = assert-uses
                                                     assert       = assert
                                                     is_condition = abap_false
                                           CHANGING  view         = view ) ) TO columns.
    ENDLOOP.
    view-columns = columns.
    result = entity.
    result-view = view.
    CLEAR result-draft.
  ENDMETHOD.


  METHOD to_sql.
    DATA(where) = |entity { entity-name }: @assert of { assert-field }|.
    DATA aliases TYPE zif_acap_model=>ty_renames.
    DATA(sources) = zcl_acap_model=>expression_source( EXPORTING service = service entity = entity uses = uses where = where
                                                                 line = assert-line
                                                       IMPORTING aliases = aliases
                                                       CHANGING  view = view ).
    " an empty date or time stamp is null, as the client sees it: nothing is before or after it
    LOOP AT sources-fields INTO DATA(field) WHERE edm = `Edm.Date` OR edm = `Edm.DateTimeOffset`.
      IF find( val = text pcre = |\\b{ field-prop }\\b| ) < 0.
        CONTINUE.
      ENDIF.
      READ TABLE aliases ASSIGNING FIELD-SYMBOL(<alias>) WITH KEY field = field-name.
      IF sy-subrc <> 0.
        APPEND VALUE #( field = field-name prop = |p~{ field-name }| ) TO aliases ASSIGNING <alias>.
      ELSEIF find( val = <alias>-prop sub = `case` ) >= 0.
        CONTINUE.
      ENDIF.
      " the function takes every type of date and time stamp; an empty one is in the year 1 or in none
      <alias>-prop = |( case when extract_year( { <alias>-prop } ) > 1 then { <alias>-prop } end )|.
    ENDLOOP.

    TYPES: BEGIN OF ty_found,
             word   TYPE string,
             column TYPE string,
           END OF ty_found.
    DATA found TYPE STANDARD TABLE OF ty_found WITH EMPTY KEY.
    LOOP AT assert-existences INTO DATA(existence).
      IF find( val = text pcre = |\\b{ existence-name }\\b| ) < 0.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( word   = existence-name
                      column = join_existing( EXPORTING service = service entity = entity existence = existence assert = assert
                                              CHANGING  view = view ) ) TO found.
      INSERT VALUE #( name = existence-name prop = existence-name edm = `Edm.Boolean` length = 1
                      type_kind = cl_abap_typedescr=>typekind_char ) INTO TABLE sources-fields.
    ENDLOOP.

    TRY.
        IF is_condition = abap_true.
          result = zcl_acap_filter=>parse( text = text entity = sources embedded = abap_true empty_is_null = abap_true )-where.
        ELSE.
          DATA(items) = zcl_acap_filter=>compute( text = |{ text } as zmessage| entity = sources empty_is_null = abap_true ).
          DATA(item) = items[ 1 ].
          IF item-edm <> `Edm.String`.
            RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `the values behind then are messages: texts in quotes` ).
          ENDIF.
          result = item-sql.
        ENDIF.
      CATCH zcx_axp_http_error INTO DATA(error).
        DATA(message) = error->message.
        LOOP AT uses INTO DATA(use).
          message = replace( val = message pcre = |\\bzp{ sy-tabix }\\b| with = replace( val = use sub = `/` with = `.` occ = 0 ) occ = 0 ).
        ENDLOOP.
        RAISE EXCEPTION NEW zcx_acap_declaration(
          message = |{ where }: { replace( val = replace( val = message sub = `$filter: ` with = `` )
                                           sub = `in $compute` with = `here` ) }|
          line    = assert-line ).
    ENDTRY.
    result = zcl_acap_model=>with_aliases( sql = result aliases = aliases ).
    LOOP AT found INTO DATA(one).
      result = replace( val = result sub = |p~{ one-word } = 'X'| with = |{ one-column } IS NOT NULL| occ = 0 ).
    ENDLOOP.
  ENDMETHOD.


  METHOD join_existing.
    DATA(where) = |entity { entity-name }: @assert of { assert-field }|.
    READ TABLE entity-collections INTO DATA(navigation) WITH KEY name = existence-path.
    IF sy-subrc <> 0.
      READ TABLE entity-associations INTO navigation WITH KEY name = existence-path.
    ENDIF.
    IF sy-subrc <> 0.
      RAISE EXCEPTION NEW zcx_acap_declaration(
        message = |{ where }: { entity-name } has no association or composition { existence-path }| line = assert-line ).
    ENDIF.
    DATA(target) = service-entities[ name = navigation-target ].
    IF target-multiplied = abap_true.
      RAISE EXCEPTION NEW zcx_acap_declaration(
        message = |{ where }: { target-name } has a field over a to-many path itself| line = assert-line ).
    ENDIF.

    " what the projection of the target leaves out does not exist
    DATA(inner) = VALUE zif_acap_model=>ty_view( ).
    IF target-view-condition IS NOT INITIAL.
      inner = VALUE #( joins = target-view-joins condition = target-view-condition ).
    ENDIF.
    IF existence-text IS NOT INITIAL.
      DATA(condition) = to_sql( EXPORTING service      = service
                                          entity       = target
                                          text         = existence-text
                                          uses         = existence-uses
                                          assert       = assert
                                          is_condition = abap_true
                                CHANGING  view         = inner ).
      inner-condition = COND #( WHEN inner-condition IS INITIAL THEN condition ELSE |( { inner-condition } ) AND ( { condition } )| ).
    ENDIF.
    DATA(names) = VALUE string_table( ).
    LOOP AT navigation-links INTO DATA(link).
      IF NOT line_exists( names[ table_line = link-child_field ] ).
        APPEND link-child_field TO names.
      ENDIF.
    ENDLOOP.
    inner-columns = VALUE #( FOR name IN names ( name = name alias = `p` column = name ) ).
    target-view = inner.
    CLEAR target-draft.

    DATA(alias) = |x{ lines( view-joins ) + 1 }|.
    APPEND VALUE #( path   = |exists { alias }|
                    alias  = alias
                    parent = `p`
                    source = zcl_acap_source=>named( |SELECT DISTINCT { concat_lines_of( table = names sep = `, ` ) } |
                                                  && |FROM { zcl_acap_source=>from( target ) }| )
                    links  = navigation-links ) TO view-joins.
    result = |{ alias }~{ names[ 1 ] }|.
  ENDMETHOD.


  METHOD failures.
    TRY.
        DATA(shown) = readable( service = service entity = entity ).
      CATCH zcx_acap_declaration INTO DATA(wrong).
        RAISE EXCEPTION zcx_axp_http_error=>internal( message = wrong->get_text( ) ).
    ENDTRY.
    DATA(structure) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_name( to_upper( entity-source ) ) ).
    DATA components TYPE cl_abap_structdescr=>component_table.
    DATA messages TYPE string_table.
    LOOP AT shown-view-columns INTO DATA(column).
      IF column-expression IS INITIAL.
        APPEND VALUE #( name = to_upper( column-name ) type = structure->get_component_type( to_upper( column-name ) ) ) TO components.
      ELSE.
        APPEND VALUE #( name = to_upper( column-name ) type = cl_abap_elemdescr=>get_string( ) ) TO components.
        APPEND |{ column-name } IS NOT NULL| TO messages.
      ENDIF.
    ENDLOOP.
    DATA(type) = cl_abap_tabledescr=>create( cl_abap_structdescr=>create( components ) ).
    DATA rows TYPE REF TO data.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    CREATE DATA rows TYPE HANDLE type.
    ASSIGN rows->* TO <rows>.
    DATA(columns) = concat_lines_of( table = VALUE string_table( FOR one IN shown-view-columns ( one-name ) ) sep = `, ` ).
    DATA(statement) = zcl_acap_source=>with(
         |SELECT { columns } FROM { zcl_acap_source=>from( shown ) } |
      && |WHERE ( { where } ) AND ( { concat_lines_of( table = messages sep = ` OR ` ) } )| ).
    TRY.
        WITH (statement) INTO CORRESPONDING FIELDS OF TABLE @<rows> UP TO @most_rows ROWS.
      CATCH cx_sy_dynamic_osql_error cx_sy_open_sql_error INTO DATA(error).
        RAISE EXCEPTION zcx_axp_http_error=>internal( message = |@assert of { entity-name }: { error->get_text( ) }| ).
    ENDTRY.
    LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<row>).
      DATA(finding) = VALUE ty_finding( entity = entity-name ).
      CREATE DATA finding-row TYPE (entity-source).
      MOVE-CORRESPONDING <row> TO finding-row->*.
      LOOP AT entity-asserts INTO DATA(assert).
        ASSIGN COMPONENT |ZF{ sy-tabix }| OF STRUCTURE <row> TO FIELD-SYMBOL(<message>).
        IF <message> IS INITIAL.
          CONTINUE.
        ENDIF.
        finding-target = entity-fields[ name = assert-field ]-prop.
        finding-message = <message>.
        finding-fields = VALUE #( ( assert-field ) ( LINES OF assert-fields ) ).
        finding-reaches = xsdbool( assert-uses IS NOT INITIAL OR assert-existences IS NOT INITIAL ).
        APPEND finding TO result.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
