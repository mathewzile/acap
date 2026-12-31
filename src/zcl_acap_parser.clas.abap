CLASS zcl_acap_parser DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! Turns the lines of a service declaration into a model of what was written.
    "! Annotations are written as in CAP: those of an entity, action or function above it, those of a field to
    "! the right of the field. Text behind two slashes is a comment
    CLASS-METHODS parse
      IMPORTING lines         TYPE string_table
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_declaration
      RAISING   zcx_acap_declaration.

    "! A condition of a restriction as CAP writes it, turned into the syntax of $filter. What is $filter
    "! syntax already stays as it is, and so does all quoted text
    CLASS-METHODS filter_text
      IMPORTING condition     TYPE string
                line          TYPE i
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.

  PRIVATE SECTION.
    CLASS-METHODS on_entity
      IMPORTING groups TYPE zcl_acap_annotation=>ty_groups
      CHANGING  entity TYPE zif_acap_model=>ty_decl_entity
      RAISING   zcx_acap_declaration.
    "! The type at position pos: String, String(20), Decimal(9,2), a declared type, each also with []; moves pos behind it
    CLASS-METHODS type_at
      IMPORTING tokens        TYPE string_table
                line          TYPE i
      CHANGING  pos           TYPE i
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_param
      RAISING   zcx_acap_declaration.
    "! Takes the text of .message out of the annotation of a check
    CLASS-METHODS check_text
      IMPORTING field  TYPE string
      CHANGING  group  TYPE zcl_acap_annotation=>ty_group
                entity TYPE zif_acap_model=>ty_decl_entity
      RAISING   zcx_acap_declaration.
    "! @assert.unique.<name>: [ <field>, ... ]
    CLASS-METHODS uniqueness
      IMPORTING group  TYPE zcl_acap_annotation=>ty_group
      CHANGING  entity TYPE zif_acap_model=>ty_decl_entity
      RAISING   zcx_acap_declaration.
    "! values: what the enum of the field lists
    CLASS-METHODS on_field
      IMPORTING groups TYPE zcl_acap_annotation=>ty_groups
                field  TYPE string
                values TYPE zif_acap_model=>ty_enum_values
      CHANGING  entity TYPE zif_acap_model=>ty_decl_entity
      RAISING   zcx_acap_declaration.
    "! Reads the field list of an entity at position at, { a, b as c } and excluding { d }, and moves at behind it
    CLASS-METHODS projection
      IMPORTING tokens TYPE zcl_acap_annotation=>ty_tokens
                reader TYPE REF TO zcl_acap_annotation
      CHANGING  at     TYPE i
                entity TYPE zif_acap_model=>ty_decl_entity
      RAISING   zcx_acap_declaration.
    "! True when an item of the field list is worked out: price * quantity as total
    CLASS-METHODS is_expression
      IMPORTING words         TYPE string_table
      RETURNING VALUE(result) TYPE abap_bool.
    "! @assert: (case when <condition> then '<message>' end)
    CLASS-METHODS assertion
      IMPORTING group         TYPE zcl_acap_annotation=>ty_group
                field         TYPE string
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_assert
      RAISING   zcx_acap_declaration.
    "! <expression> as <name> [: <Type>[(<length>[,<decimals>])]]
    CLASS-METHODS calculation
      IMPORTING tokens        TYPE zcl_acap_annotation=>ty_tokens
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_decl_path
      RAISING   zcx_acap_declaration.
    "! Reads enum, the opening brace and what follows, up to the closing one
    CLASS-METHODS enum
      IMPORTING tokens        TYPE zcl_acap_annotation=>ty_tokens
      CHANGING  at            TYPE i
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_enum_values
      RAISING   zcx_acap_declaration.
    "! Title or description, of a field or of the entity (no field)
    CLASS-METHODS label
      IMPORTING group  TYPE zcl_acap_annotation=>ty_group
                field  TYPE string OPTIONAL
      CHANGING  labels TYPE zif_acap_model=>ty_labels
      RAISING   zcx_acap_declaration.
    CLASS-METHODS authorization
      IMPORTING group  TYPE zcl_acap_annotation=>ty_group
      CHANGING  entity TYPE zif_acap_model=>ty_decl_entity
      RAISING   zcx_acap_declaration.
    CLASS-METHODS restrictions
      IMPORTING group         TYPE zcl_acap_annotation=>ty_group
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_restrictions
      RAISING   zcx_acap_declaration.
    "! The values of requires: one text or a list, any of them is enough
    CLASS-METHODS requirements
      IMPORTING group         TYPE zcl_acap_annotation=>ty_group
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_restrictions
      RAISING   zcx_acap_declaration.
    "! OBJECT FIELD=VALUE as object and fields; empty for the roles of CAP that every user has
    CLASS-METHODS role
      IMPORTING text          TYPE string
                hint          TYPE string
                line          TYPE i
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_restriction
      RAISING   zcx_acap_declaration.
    CLASS-METHODS side_effect
      IMPORTING group         TYPE zcl_acap_annotation=>ty_group
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_side_effect
      RAISING   zcx_acap_declaration.
    CLASS-METHODS value_list
      IMPORTING group         TYPE zcl_acap_annotation=>ty_group
                field         TYPE string
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_value_list
      RAISING   zcx_acap_declaration.
    CLASS-METHODS range
      IMPORTING group         TYPE zcl_acap_annotation=>ty_group
                field         TYPE string
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_range
      RAISING   zcx_acap_declaration.
    "! The texts of a list like ['a', 'b'], or the one text written without the brackets
    CLASS-METHODS texts
      IMPORTING group         TYPE zcl_acap_annotation=>ty_group
                hint          TYPE string
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_acap_declaration.
    "! Keeps an annotation of the UI vocabulary for ZCL_ACAP_VOCABULARY; an error if the term is not for this place
    CLASS-METHODS keep
      IMPORTING group       TYPE zcl_acap_annotation=>ty_group
                places      TYPE string
                field       TYPE string OPTIONAL
      CHANGING  annotations TYPE zif_acap_model=>ty_annotations
      RAISING   zcx_acap_declaration.
    CLASS-METHODS fail
      IMPORTING message TYPE string
                line    TYPE i
      RAISING   zcx_acap_declaration.
    CLASS-METHODS check_name
      IMPORTING name TYPE string
                what TYPE string
                line TYPE i
      RAISING   zcx_acap_declaration.
    "! A comma separated list of names starting at token from; a name may be followed by the keyword as and another name
    CLASS-METHODS names
      IMPORTING tokens        TYPE string_table
                from          TYPE i
                what          TYPE string
                line          TYPE i
      EXPORTING spellings     TYPE string_table
                aliases       TYPE zif_acap_model=>ty_renames
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_acap_declaration.
    "! Adds the written names and aliases of one key or field line to the entity
    CLASS-METHODS add_names
      IMPORTING spellings TYPE string_table
                aliases   TYPE zif_acap_model=>ty_renames
                line      TYPE i
      CHANGING  entity    TYPE zif_acap_model=>ty_decl_entity
      RAISING   zcx_acap_declaration.
ENDCLASS.



CLASS zcl_acap_parser IMPLEMENTATION.

  METHOD fail.
    RAISE EXCEPTION NEW zcx_acap_declaration( message = message line = line ).
  ENDMETHOD.


  METHOD keep.
    DATA(name) = substring( val = group-name off = 1 ).
    LOOP AT VALUE string_table( FOR i = 0 WHILE i < strlen( places ) ( substring( val = places off = i len = 1 ) ) ) INTO DATA(place).
      IF zcl_acap_vocabulary=>applies( name = name to = place ).
        READ TABLE annotations ASSIGNING FIELD-SYMBOL(<kept>) WITH KEY field = field name = name qualifier = group-qualifier.
        IF sy-subrc <> 0.
          APPEND VALUE #( field = field name = name qualifier = group-qualifier line = group-line ) TO annotations ASSIGNING <kept>.
        ENDIF.
        APPEND LINES OF group-values TO <kept>-values.
        RETURN.
      ENDIF.
    ENDLOOP.
    TYPES: BEGIN OF ty_hint,
             place TYPE string,
             text  TYPE string,
           END OF ty_hint.
    TYPES ty_hints TYPE STANDARD TABLE OF ty_hint WITH EMPTY KEY.
    DATA hints TYPE string_table.
    LOOP AT VALUE ty_hints( ( place = zcl_acap_vocabulary=>place-entity     text = `above an entity` )
                            ( place = zcl_acap_vocabulary=>place-property   text = `to the right of a field` )
                            ( place = zcl_acap_vocabulary=>place-navigation text = `to the right of an association` )
                            ( place = zcl_acap_vocabulary=>place-operation  text = `above an action or function` )
                            ( place = zcl_acap_vocabulary=>place-parameter  text = `behind the type of a parameter` )
                            ( place = zcl_acap_vocabulary=>place-service    text = `above the service` )
                            ( place = `R`                                   text = `in a record` )
                            ( place = `A`                                   text = `on another annotation` ) ) INTO DATA(hint).
      IF zcl_acap_vocabulary=>applies( name = name to = hint-place ).
        APPEND hint-text TO hints.
      ENDIF.
    ENDLOOP.
    fail( message = COND #( WHEN hints IS INITIAL THEN |{ group-name } does not belong here|
                            ELSE |{ group-name } is written { concat_lines_of( table = hints sep = ` or ` ) }| )
          line    = group-line ).
  ENDMETHOD.


  METHOD check_name.
    IF NOT matches( val = name pcre = `[A-Za-z][A-Za-z0-9_]*` ).
      fail( message = |'{ name }' is not a valid { what } name| line = line ).
    ENDIF.
  ENDMETHOD.


  METHOD add_names.
    APPEND LINES OF spellings TO entity-listed.
    LOOP AT aliases INTO DATA(alias).
      IF line_exists( entity-renames[ field = alias-field ] ).
        fail( message = |{ alias-field } has two aliases| line = line ).
      ENDIF.
      INSERT alias INTO TABLE entity-renames.
    ENDLOOP.
  ENDMETHOD.


  METHOD names.
    CLEAR: spellings, aliases.
    DATA expect_name TYPE abap_bool VALUE abap_true.
    DATA index TYPE i.
    index = from.
    WHILE index <= lines( tokens ).
      DATA(token) = tokens[ index ].
      IF expect_name = abap_true.
        check_name( name = token what = what line = line ).
        INSERT to_lower( token ) INTO TABLE result.
        APPEND token TO spellings.
        IF index + 2 <= lines( tokens ).
          IF to_lower( tokens[ index + 1 ] ) = `as`.
            check_name( name = tokens[ index + 2 ] what = `property` line = line ).
            INSERT VALUE #( field = to_lower( token ) prop = tokens[ index + 2 ] ) INTO TABLE aliases.
            index = index + 2.
          ENDIF.
        ENDIF.
      ELSEIF token <> `,`.
        fail( message = |Expected a comma before '{ token }'| line = line ).
      ENDIF.
      expect_name = xsdbool( expect_name = abap_false ).
      index = index + 1.
    ENDWHILE.
    IF result IS INITIAL OR expect_name = abap_true.
      fail( message = |The { what } list is empty or ends with a comma| line = line ).
    ENDIF.
  ENDMETHOD.


  METHOD is_expression.
    " a field is one name, with key before it and an alias behind it; everything else is worked out
    DATA(text) = concat_lines_of( table = words sep = ` ` ).
    result = xsdbool( text IS NOT INITIAL
                      AND NOT matches( val  = text
                                       pcre = `(?i)(key\s)?[a-z_]\w*(\.[a-z_]\w*)*(\sas\s[a-z_]\w*)?` )
                      AND matches( val = text pcre = `(?i).*\sas\s[a-z_]\w*(\s:\s\w+(\s\(\s\d+(\s,\s\d+)?\s\))?)?` ) ).
  ENDMETHOD.


  METHOD assertion.
    IF lines( group-values ) <> 1 OR group-values[ 1 ]-path IS NOT INITIAL
        OR group-values[ 1 ]-kind <> zcl_acap_annotation=>kind-expression.
      fail( message = `Write once: @assert: (case when <condition> then '<message>' end)` line = group-line ).
    ENDIF.
    TRY.
        DATA(words) = NEW zcl_acap_annotation( VALUE #( ( group-values[ 1 ]-text ) ) )->statements( ).
        DATA(expression) = zcl_acap_cql=>assertion( VALUE #( words[ 1 ] OPTIONAL ) ).
      CATCH zcx_acap_declaration INTO DATA(error).
        fail( message = |@assert of { field }: { error->message }| line = group-line ).
    ENDTRY.
    result = VALUE #( field      = field
                      text       = expression-text
                      uses       = expression-paths
                      existences = expression-existences
                      fields     = expression-fields
                      line       = group-line ).
  ENDMETHOD.


  METHOD calculation.
    DATA(words) = tokens.
    result-line = tokens[ 1 ]-line.
    result-path = `=`.
    " the type behind the alias: String(60), Decimal(9,2)
    DATA(as) = 0.
    LOOP AT words INTO DATA(word).
      IF to_lower( word-text ) = `as`.
        as = sy-tabix.
      ENDIF.
    ENDLOOP.
    " of cast( x as Integer ) it would be the wrong one, but then the alias follows behind it
    result-prop = words[ as + 1 ]-text.
    result-name = to_lower( result-prop ).
    check_name( name = result-prop what = `property` line = result-line ).
    result-type = VALUE #( words[ as + 3 ]-text OPTIONAL ).
    DATA(length) = VALUE string( words[ as + 5 ]-text OPTIONAL ).
    DATA(decimals) = VALUE string( words[ as + 7 ]-text OPTIONAL ).
    IF strlen( length ) > 4 OR strlen( decimals ) > 2.
      fail( message = |{ result-prop }: { result-type }({ length }) is too long| line = result-line ).
    ENDIF.
    result-length = COND #( WHEN length IS NOT INITIAL THEN length ).
    result-decimals = COND #( WHEN decimals IS NOT INITIAL THEN decimals ).
    DELETE words FROM as.
    DATA(expression) = zcl_acap_cql=>value( words ).
    result-expression = expression-text.
    result-uses = expression-paths.
  ENDMETHOD.


  METHOD projection.
    DATA(hint) = `Write each item as [key] <field> [as <alias>] or <expression> as <name> [: <Type>], with [@annotation ...] behind it, or *; virtual, enum and associations go below the entity`.
    DATA(all) = abap_true.
    DATA(line) = tokens[ at ]-line.
    DATA written TYPE string_table.
    DATA aliases TYPE zif_acap_model=>ty_renames.
    DATA words TYPE string_table.
    DATA right TYPE zcl_acap_annotation=>ty_values.

    IF tokens[ at ]-text = `{`.
      all = abap_false.
      at = at + 1.
      DO.
        IF at > lines( tokens ).
          fail( message = `The field list is not closed` line = tokens[ lines( tokens ) ]-line ).
        ENDIF.
        line = tokens[ at ]-line.
        DATA(token) = tokens[ at ]-text.
        IF token = `}`.
          at = at + 1.
          EXIT.
        ENDIF.
        CLEAR: words, right.
        DATA(first) = at.
        DATA(depth) = 0.
        WHILE at <= lines( tokens ).
          token = tokens[ at ]-text.
          IF ( token = `,` AND depth = 0 ) OR token = `}` OR substring( val = token len = 1 ) = `@`.
            EXIT.
          ENDIF.
          depth = depth + COND i( WHEN token = `(` THEN 1 WHEN token = `)` THEN -1 ).
          APPEND token TO words.
          at = at + 1.
        ENDWHILE.
        WHILE at <= lines( tokens ).
          IF substring( val = tokens[ at ]-text len = 1 ) <> `@`.
            EXIT.
          ENDIF.
          reader->read( EXPORTING tokens = tokens CHANGING at = at values = right ).
        ENDWHILE.

        IF concat_lines_of( words ) = `*`.
          IF all = abap_true OR right IS NOT INITIAL.
            fail( message = `The field list takes one *, without annotations` line = line ).
          ENDIF.
          all = abap_true.
        ELSEIF is_expression( words ) = abap_true.
          DATA(calculated) = calculation( VALUE #( FOR one IN tokens FROM first TO first + lines( words ) - 1 ( one ) ) ).
          IF line_exists( entity-paths[ name = calculated-name ] ) OR line_exists( entity-projected[ table_line = calculated-name ] ).
            fail( message = |{ calculated-prop } is in the field list twice| line = line ).
          ENDIF.
          APPEND calculated TO entity-paths.
          IF right IS NOT INITIAL.
            on_field( EXPORTING groups = zcl_acap_annotation=>group( right ) field = calculated-name values = VALUE #( )
                      CHANGING  entity = entity ).
          ENDIF.
        ELSE.
          " a field may itself be called key
          DATA(is_key) = xsdbool( lines( words ) = 2 OR lines( words ) = 4 ).
          IF is_key = abap_true AND to_lower( words[ 1 ] ) = `key`.
            DELETE words INDEX 1.
          ENDIF.
          IF lines( words ) <> 1 AND lines( words ) <> 3.
            fail( message = hint line = line ).
          ENDIF.
          IF lines( words ) = 3 AND to_lower( VALUE string( words[ 2 ] OPTIONAL ) ) <> `as`.
            fail( message = hint line = line ).
          ENDIF.
          DATA(field) = ``.
          IF words[ 1 ] CS `.`.
            " a field of another entity: Status.name as statusText; without an alias it keeps its name
            SPLIT words[ 1 ] AT `.` INTO TABLE DATA(steps).
            LOOP AT steps INTO DATA(step).
              check_name( name = step what = `field` line = line ).
            ENDLOOP.
            DATA(prop) = COND string( WHEN lines( words ) = 3 THEN words[ 3 ] ELSE steps[ lines( steps ) ] ).
            check_name( name = prop what = `property` line = line ).
            field = to_lower( prop ).
            IF line_exists( entity-paths[ name = field ] ).
              fail( message = |{ prop } is in the field list twice| line = line ).
            ENDIF.
            APPEND VALUE #( name = field prop = prop path = concat_lines_of( table = steps sep = `/` ) line = line ) TO entity-paths.
          ELSE.
            DATA(fields) = names( EXPORTING tokens = words from = 1 what = `field` line = line
                                  IMPORTING spellings = written aliases = aliases ).
            field = fields[ 1 ].
            IF line_exists( entity-projected[ table_line = field ] ).
              fail( message = |{ written[ 1 ] } is in the field list twice| line = line ).
            ENDIF.
            APPEND field TO entity-projected.
            add_names( EXPORTING spellings = written aliases = aliases line = line CHANGING entity = entity ).
          ENDIF.
          IF is_key = abap_true.
            APPEND field TO entity-keys.
          ENDIF.
          IF right IS NOT INITIAL.
            on_field( EXPORTING groups = zcl_acap_annotation=>group( right ) field = field values = VALUE #( )
                      CHANGING  entity = entity ).
          ENDIF.
        ENDIF.

        IF at <= lines( tokens ).
          token = tokens[ at ]-text.
          IF token = `,`.
            at = at + 1.
          ELSEIF token <> `}`.
            fail( message = |Expected a comma before '{ token }' in the field list| line = tokens[ at ]-line ).
          ENDIF.
        ENDIF.
      ENDDO.
      IF all = abap_false AND entity-projected IS INITIAL AND entity-paths IS INITIAL.
        fail( message = `The field list is empty` line = line ).
      ENDIF.
      entity-subset = xsdbool( all = abap_false ).
    ENDIF.

    IF to_lower( VALUE string( tokens[ at ]-text OPTIONAL ) ) = `excluding`.
      line = tokens[ at ]-line.
      IF VALUE string( tokens[ at + 1 ]-text OPTIONAL ) <> `{`.
        fail( message = `Write: excluding { <field>, ... }` line = line ).
      ENDIF.
      IF all = abap_false.
        fail( message = `excluding leaves fields out of *: write { *, ... } excluding { ... }, or only list the fields to expose` line = line ).
      ENDIF.
      at = at + 2.
      CLEAR words.
      WHILE at <= lines( tokens ).
        IF tokens[ at ]-text = `}`.
          EXIT.
        ENDIF.
        APPEND tokens[ at ]-text TO words.
        at = at + 1.
      ENDWHILE.
      at = at + 1.
      entity-excluded = names( EXPORTING tokens = words from = 1 what = `excluded field` line = line
                               IMPORTING aliases = aliases ).
      IF aliases IS NOT INITIAL.
        fail( message = `An excluded field has no alias` line = line ).
      ENDIF.
    ENDIF.

    IF all = abap_true.
      LOOP AT entity-projected INTO field.
        IF NOT line_exists( entity-excluded[ table_line = field ] ).
          fail( message = |{ field } is in * already: name it in excluding too, or annotate and rename it below the entity|
                line    = line ).
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD enum.
    DATA(line) = tokens[ at ]-line.
    at = at + 2.
    DO.
      " the braces are balanced: ZCL_ACAP_ANNOTATION checked that
      IF tokens[ at ]-text = `}`.
        at = at + 1.
        EXIT.
      ENDIF.
      DATA(symbol) = tokens[ at ]-text.
      check_name( name = symbol what = `enum value` line = tokens[ at ]-line ).
      at = at + 1.
      " as in CAP, a name without a value is its own value
      DATA(code) = symbol.
      IF tokens[ at ]-text = `=`.
        at = at + 1.
        code = replace( val = tokens[ at ]-text sub = `'` with = `` occ = 0 ).
        IF NOT matches( val = code pcre = `[A-Za-z0-9_.\-]*` ).
          fail( message = |enum: a value holds letters, digits, _ . - only, not '{ code }'| line = tokens[ at ]-line ).
        ENDIF.
        at = at + 1.
      ENDIF.
      APPEND VALUE #( name = symbol value = code ) TO result.
      DATA(next) = tokens[ at ]-text.
      IF next = `;` OR next = `,`.
        at = at + 1.
      ELSEIF next <> `}`.
        fail( message = |enum: expected ; before '{ next }'| line = tokens[ at ]-line ).
      ENDIF.
    ENDDO.
    IF result IS INITIAL.
      fail( message = `Write: enum { Name = 'code'; ... }` line = line ).
    ENDIF.
  ENDMETHOD.


  METHOD label.
    IF lines( group-values ) <> 1 OR group-values[ 1 ]-path IS NOT INITIAL
        OR group-values[ 1 ]-kind <> zcl_acap_annotation=>kind-text.
      fail( message = |Write: { group-name }: '<text>'| line = group-line ).
    ENDIF.
    READ TABLE labels ASSIGNING FIELD-SYMBOL(<label>) WITH KEY field = field.
    IF sy-subrc <> 0.
      APPEND VALUE #( field = field ) TO labels ASSIGNING <label>.
    ENDIF.
    IF group-name = `@title` OR group-name = `@Common.Label`.
      <label>-title = group-values[ 1 ]-text.
    ELSE.
      <label>-description = group-values[ 1 ]-text.
    ENDIF.
  ENDMETHOD.


  METHOD texts.
    LOOP AT group-values INTO DATA(value).
      IF value-kind <> zcl_acap_annotation=>kind-text OR NOT matches( val = value-path pcre = `(?:\[\d+\])?` ).
        fail( message = |Write: { group-name }: { hint }| line = group-line ).
      ENDIF.
      APPEND value-text TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD authorization.
    DATA(hint) = `Write: @auth: { object: 'OBJECT', FIELD: 'value', ... }`.
    LOOP AT group-values INTO DATA(value).
      IF value-kind <> zcl_acap_annotation=>kind-text OR NOT matches( val = value-path pcre = `\.\w+` ).
        fail( message = hint line = group-line ).
      ENDIF.
      DATA(id) = substring( val = value-path off = 1 ).
      IF to_lower( id ) = `object`.
        check_name( name = value-text what = `authorization object` line = value-line ).
        entity-auth = to_lower( value-text ).
        CONTINUE.
      ENDIF.
      check_name( name = id what = `authorization field` line = value-line ).
      IF to_lower( id ) = `actvt`.
        fail( message = `ACTVT is set by ACAP from the operation` line = value-line ).
      ENDIF.
      APPEND to_upper( id ) && `=` && to_upper( value-text ) TO entity-auth_ids.
    ENDLOOP.
    IF entity-auth IS INITIAL.
      fail( message = hint line = group-line ).
    ENDIF.
    IF lines( entity-auth_ids ) > 3.
      fail( message = `@auth takes at most 3 fixed fields besides ACTVT` line = group-line ).
    ENDIF.
  ENDMETHOD.


  METHOD filter_text.
    " quoted text comes first, so that nothing inside it is found by the other alternatives
    FIND ALL OCCURRENCES OF PCRE
      `(?i)'[^']*(?:''[^']*)*'|\s+is\s+not\s+null\b|\s+is\s+null\b|\s*=\s*\$user\.\w+|\s*(?:<=|>=|<>|!=|=|<|>)\s*|\$user\.\w+|\b[a-z_]\w*(?:\.\w+)+|\bexists\b`
      IN condition RESULTS DATA(found).
    DATA(from) = 0.
    LOOP AT found INTO DATA(hit).
      result = result && substring( val = condition off = from len = hit-offset - from ).
      from = hit-offset + hit-length.
      DATA(part) = substring( val = condition off = hit-offset len = hit-length ).
      DATA(word) = to_lower( condense( part ) ).
      CASE substring( val = word len = 1 ).
        WHEN `'`.
          result = result && part.
        WHEN `=` OR `<` OR `>` OR `!`.
          FIND PCRE `\$user\.\w+` IN part MATCH OFFSET DATA(user).
          IF sy-subrc = 0.
            result = result && ` in ` && substring( val = part off = user ).
          ELSE.
            result = result && SWITCH string( word
                                              WHEN `=`  THEN ` eq `
                                              WHEN `<>` OR `!=` THEN ` ne `
                                              WHEN `<`  THEN ` lt `
                                              WHEN `<=` THEN ` le `
                                              WHEN `>`  THEN ` gt `
                                              ELSE ` ge ` ).
          ENDIF.
        WHEN `$`.
          result = result && part.
        WHEN OTHERS.
          IF word = `exists`.
            fail( message = `@restrict: write <Collection>/any(x: x/<field> eq ...) instead of exists` line = line ).
          ENDIF.
          IF word CP `is *null`.
            result = result && COND string( WHEN word CS ` not ` THEN ` ne null` ELSE ` eq null` ).
          ELSE.
            result = result && replace( val = part sub = `.` with = `/` occ = 0 ).
          ENDIF.
      ENDCASE.
    ENDLOOP.
    result = condense( val = result && substring( val = condition off = from ) from = `` ).
  ENDMETHOD.


  METHOD restrictions.
    TYPES: BEGIN OF ty_grant,
             index  TYPE string,
             events TYPE string_table,
             roles  TYPE string_table,
             where  TYPE string,
             line   TYPE i,
           END OF ty_grant.
    DATA grants TYPE STANDARD TABLE OF ty_grant WITH EMPTY KEY.
    DATA(hint) = `Write: @restrict: [{ grant: ['READ', ...], to: 'OBJECT FIELD=VALUE', where: (<condition>) }]`.

    LOOP AT group-values INTO DATA(value).
      FIND PCRE `^\[(\d+)\]\.(\w+)(?:\[\d+\])?$` IN value-path SUBMATCHES DATA(index) DATA(part).
      IF sy-subrc <> 0 OR value-kind = zcl_acap_annotation=>kind-nothing.
        fail( message = hint line = group-line ).
      ENDIF.
      READ TABLE grants ASSIGNING FIELD-SYMBOL(<grant>) WITH KEY index = index.
      IF sy-subrc <> 0.
        APPEND VALUE #( index = index line = value-line ) TO grants ASSIGNING <grant>.
      ENDIF.
      CASE to_lower( part ).
        WHEN `grant`.
          IF NOT matches( val = value-text pcre = `\*|[A-Za-z]\w*` ).
            fail( message = hint line = value-line ).
          ENDIF.
          APPEND to_upper( value-text ) TO <grant>-events.
        WHEN `to`.
          APPEND value-text TO <grant>-roles.
        WHEN `where`.
          <grant>-where = filter_text( condition = value-text line = value-line ).
          IF <grant>-where IS INITIAL.
            fail( message = `@restrict: where is empty` line = value-line ).
          ENDIF.
        WHEN OTHERS.
          fail( message = |{ hint }; '{ part }' is none of them| line = value-line ).
      ENDCASE.
    ENDLOOP.

    LOOP AT grants INTO DATA(grant).
      IF grant-events IS INITIAL.
        fail( message = |{ hint }; grant is missing| line = grant-line ).
      ENDIF.
      DATA(restriction) = VALUE zif_acap_model=>ty_restriction( events = grant-events condition = grant-where line = grant-line ).
      IF grant-roles IS INITIAL.
        APPEND restriction TO result.
      ENDIF.
      " any of the objects is enough: a grant for each
      LOOP AT grant-roles INTO DATA(role).
        DATA(needed) = role( text = role hint = `@restrict: write to: 'OBJECT FIELD=VALUE'` line = grant-line ).
        restriction-object = needed-object.
        restriction-fields = needed-fields.
        APPEND restriction TO result.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD role.
    result-line = line.
    DATA(words) = condense( text ).
    IF to_lower( words ) = `any` OR to_lower( words ) = `authenticated-user`.
      RETURN.
    ENDIF.
    IF NOT matches( val = words pcre = `[A-Za-z_/][\w/]*(?:\s\w+=[^\s=]+)*` ).
      fail( message = |{ hint }, not '{ text }'| line = line ).
    ENDIF.
    SPLIT words AT ` ` INTO TABLE DATA(parts).
    result-object = to_lower( parts[ 1 ] ).
    LOOP AT parts INTO DATA(pair) FROM 2.
      IF to_upper( pair ) CP `ACTVT=*`.
        fail( message = `ACTVT is set by ACAP from the operation` line = line ).
      ENDIF.
      APPEND to_upper( pair ) TO result-fields.
    ENDLOOP.
    IF lines( result-fields ) > 3.
      fail( message = |{ hint } with at most 3 fixed fields besides ACTVT| line = line ).
    ENDIF.
  ENDMETHOD.


  METHOD requirements.
    DATA(hint) = `'OBJECT FIELD=VALUE', or a list of them of which one is enough`.
    LOOP AT texts( group = group hint = hint ) INTO DATA(text).
      APPEND role( text = text hint = |Write: @requires: { hint }| line = group-line ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD side_effect.
    result = VALUE #( qualifier = group-qualifier line = group-line ).
    LOOP AT group-values INTO DATA(value).
      FIND PCRE `^\.(\w+)(?:\[\d+\])?$` IN value-path SUBMATCHES DATA(part).
      IF sy-subrc <> 0 OR ( value-kind <> zcl_acap_annotation=>kind-text AND value-kind <> zcl_acap_annotation=>kind-reference ).
        CLEAR part.
      ENDIF.
      DATA(path) = replace( val = value-text sub = `.` with = `/` occ = 0 ).
      CASE to_lower( part ).
        WHEN `sourceproperties`.
          APPEND path TO result-source_properties.
        WHEN `sourceentities`.
          APPEND path TO result-source_entities.
        WHEN `targetproperties`.
          APPEND path TO result-target_properties.
        WHEN `targetentities`.
          APPEND path TO result-target_entities.
        WHEN OTHERS.
          fail( message = `Write: @Common.SideEffects: { SourceProperties: [...], SourceEntities: [...], ` &&
                          `TargetProperties: [...], TargetEntities: [...] }`
                line    = value-line ).
      ENDCASE.
    ENDLOOP.
  ENDMETHOD.


  METHOD value_list.
    result = VALUE #( field = field line = group-line ).
    LOOP AT group-values INTO DATA(value).
      DATA(part) = to_lower( value-path ).
      DATA(index) = ``.
      FIND PCRE `^\.parameters\[(\d+)\]\.([\w$]+)$` IN part SUBMATCHES index DATA(name).
      IF sy-subrc = 0.
        WHILE lines( result-parameters ) < CONV i( index ).
          APPEND INITIAL LINE TO result-parameters.
        ENDWHILE.
        ASSIGN result-parameters[ CONV i( index ) ] TO FIELD-SYMBOL(<parameter>).
        part = name.
      ENDIF.
      IF value-kind <> zcl_acap_annotation=>kind-text AND value-kind <> zcl_acap_annotation=>kind-reference.
        CLEAR part.
      ENDIF.
      CASE part.
        WHEN `.collectionpath`.
          result-entity = value-text.
        WHEN `.label`.
          result-label = value-text.
        WHEN `$type`.
          FIND PCRE `^(?:Common\.)?ValueListParameter(InOut|In|Out|DisplayOnly)$` IN value-text SUBMATCHES <parameter>-type.
          IF sy-subrc <> 0.
            fail( message = |@Common.ValueList: '{ value-text }' is not Common.ValueListParameterInOut, In, Out or DisplayOnly|
                  line    = value-line ).
          ENDIF.
        WHEN `localdataproperty`.
          <parameter>-local = value-text.
        WHEN `valuelistproperty`.
          <parameter>-value = value-text.
        WHEN OTHERS.
          fail( message = `Write: @Common.ValueList: { CollectionPath: '<Entity>', Label: '...', Parameters: ` &&
                          `[{ $Type: 'Common.ValueListParameterInOut', LocalDataProperty: <field>, ValueListProperty: '<field>' }] }`
                line    = value-line ).
      ENDCASE.
    ENDLOOP.
  ENDMETHOD.


  METHOD range.
    DATA(hint) = `Write: @assert.range: [<min>, <max>], with _ for no limit and (<limit>) to leave the limit itself out`.
    IF lines( group-values ) <> 2 OR group-values[ 1 ]-path <> `[1]`.
      fail( message = hint line = group-line ).
    ENDIF.
    result = VALUE #( field = field line = group-line ).
    LOOP AT group-values INTO DATA(value).
      DATA(first) = xsdbool( sy-tabix = 1 ).
      DATA(limit) = value-text.
      DATA(exclusive) = abap_false.
      CASE value-kind.
        WHEN zcl_acap_annotation=>kind-number OR zcl_acap_annotation=>kind-text.
        WHEN zcl_acap_annotation=>kind-reference.
          IF limit <> `_`.
            fail( message = hint line = value-line ).
          ENDIF.
          CLEAR limit.
        WHEN zcl_acap_annotation=>kind-expression.
          exclusive = abap_true.
          limit = condense( replace( val = limit sub = `'` with = `` occ = 0 ) ).
        WHEN OTHERS.
          fail( message = hint line = value-line ).
      ENDCASE.
      IF first = abap_true.
        result-low = limit.
        result-low_exclusive = exclusive.
      ELSE.
        result-high = limit.
        result-high_exclusive = exclusive.
      ENDIF.
    ENDLOOP.
    IF result-low IS INITIAL AND result-high IS INITIAL.
      fail( message = hint line = group-line ).
    ENDIF.
  ENDMETHOD.


  METHOD on_entity.
    " writable unless the declaration says otherwise, as in CAP; a singleton is one row that exists
    DATA(singleton) = abap_false.
    DATA(read_only) = abap_false.
    DATA(insertable) = abap_undefined.
    DATA(updatable) = abap_undefined.
    DATA(deletable) = abap_undefined.

    LOOP AT groups INTO DATA(group).
      " with a condition (status <> 'X') it tells the user interface about one row; the service does not check it, as in CAP
      IF group-name CP `@Capabilities.*Restrictions.*able`.
        DATA(first) = group-values[ 1 ].
        IF first-path IS NOT INITIAL OR first-kind <> zcl_acap_annotation=>kind-boolean.
          DATA(size_of_term) = find( val = group-name sub = `.` occ = -1 ).
          LOOP AT group-values ASSIGNING FIELD-SYMBOL(<value>).
            <value>-path = substring( val = group-name off = size_of_term ) && <value>-path.
          ENDLOOP.
          group-name = substring( val = group-name len = size_of_term ).
          keep( EXPORTING group = group places = zcl_acap_vocabulary=>place-entity_set CHANGING annotations = entity-annotations ).
          CONTINUE.
        ENDIF.
      ENDIF.
      CASE group-name.
        WHEN `@readonly`.
          read_only = zcl_acap_annotation=>flag( group ).
        WHEN `@Capabilities.InsertRestrictions.Insertable`.
          insertable = zcl_acap_annotation=>flag( group ).
        WHEN `@Capabilities.UpdateRestrictions.Updatable`.
          updatable = zcl_acap_annotation=>flag( group ).
        WHEN `@Capabilities.DeleteRestrictions.Deletable`.
          deletable = zcl_acap_annotation=>flag( group ).
        WHEN `@upsert`.
          entity-upsert = zcl_acap_annotation=>flag( group ).
        WHEN `@odata.singleton`.
          singleton = zcl_acap_annotation=>flag( group ).
        WHEN `@odata.draft.enabled`.
          entity-draft_enabled = zcl_acap_annotation=>flag( group ).
        WHEN `@odata.draft.table`.
          entity-draft_table = to_lower( zcl_acap_annotation=>single( group = group hint = `<database table>` ) ).
        WHEN `@cds.odata.valuelist`.
          entity-is_value_list = zcl_acap_annotation=>flag( group ).
        WHEN `@hierarchy`.
          DATA(tree) = group-values[ 1 ].
          IF lines( group-values ) <> 1 OR tree-path IS NOT INITIAL OR group-qualifier IS NOT INITIAL
              OR ( tree-kind <> zcl_acap_annotation=>kind-boolean AND tree-kind <> zcl_acap_annotation=>kind-reference ).
            fail( message = `Write: @hierarchy, or @hierarchy: <Association> with the association that leads to the parent` line = group-line ).
          ENDIF.
          entity-is_hierarchy = xsdbool( tree-text <> `false` ).
          entity-hierarchy_parent = COND #( WHEN tree-kind = zcl_acap_annotation=>kind-reference THEN tree-text ).
        WHEN `@title` OR `@Common.Label` OR `@description` OR `@Core.Description`.
          label( EXPORTING group = group CHANGING labels = entity-labels ).
        WHEN `@cds.query.limit`.
          DATA(size) = COND string( WHEN lines( group-values ) = 1 AND ( group-values[ 1 ]-path IS INITIAL
                                                                       OR to_lower( group-values[ 1 ]-path ) = `.max` )
                                    THEN group-values[ 1 ]-text ).
          IF NOT matches( val = size pcre = `[1-9][0-9]{0,4}` ) OR CONV i( size ) > 10000.
            fail( message = `Write: @cds.query.limit: <number from 1 to 10000>, or { max: <number> }` line = group-line ).
          ENDIF.
          entity-max_page_size = CONV i( size ).
        WHEN `@cds.search`.
          LOOP AT group-values INTO DATA(searched).
            DATA(name) = COND string( WHEN strlen( searched-path ) > 1 THEN substring( val = searched-path off = 1 ) ).
            IF lines( group-values ) = 1 AND searched-path IS INITIAL AND searched-kind = zcl_acap_annotation=>kind-boolean
                AND searched-text = `false`.
              entity-search_off = abap_true.
              EXIT.
            ENDIF.
            IF searched-kind <> zcl_acap_annotation=>kind-boolean OR NOT matches( val = name pcre = `\w+([./]\w+)*` )
                OR ( searched-text = `false` AND name CA `./` ).
              fail( message = `Write: @cds.search: { <field>, <Association>, <Association>.<field>, ... }, { <field>: false, ... } or false`
                    line    = searched-line ).
            ENDIF.
            " an association by itself is told from a field when both are known (ZCL_ACAP_MODEL)
            IF name CA `./`.
              APPEND replace( val = name sub = `.` with = `/` occ = 0 ) TO entity-search_paths.
              CONTINUE.
            ENDIF.
            IF searched-text = `false`.
              APPEND to_lower( name ) TO entity-not_searched.
            ELSE.
              APPEND to_lower( name ) TO entity-searchable.
            ENDIF.
            APPEND name TO entity-spellings.
          ENDLOOP.
        WHEN `@odata.mediaStream`.
          DATA(media_field) = zcl_acap_annotation=>single( group = group hint = `<field with @Core.MediaType>` ).
          IF group-values[ 1 ]-kind <> zcl_acap_annotation=>kind-reference.
            fail( message = `Write: @odata.mediaStream: <field with @Core.MediaType>` line = group-line ).
          ENDIF.
          entity-media_stream = to_lower( media_field ).
        WHEN `@assert.unique`.
          uniqueness( EXPORTING group = group CHANGING entity = entity ).
        WHEN `@auth`.
          authorization( EXPORTING group = group CHANGING entity = entity ).
        WHEN `@restrict`.
          APPEND LINES OF restrictions( group ) TO entity-restrictions.
        WHEN `@requires`.
          entity-requires = requirements( group ).
        WHEN `@Common.SideEffects`.
          APPEND side_effect( group ) TO entity-side_effects.
        WHEN `@Aggregation.ApplySupported`.
          " the record that CAP wants here follows from the fields
          IF lines( group-values ) <> 1 OR group-values[ 1 ]-path IS NOT INITIAL
              OR group-values[ 1 ]-kind <> zcl_acap_annotation=>kind-boolean.
            fail( message = `Write @Aggregation.ApplySupported alone: ACAP finds the properties to group and to aggregate` line = group-line ).
          ENDIF.
          entity-analytical = zcl_acap_annotation=>flag( group ).
        WHEN `@Aggregation.CustomAggregate`.
          fail( message = `Leave out @Aggregation.CustomAggregate: ACAP adds it for each field with @Aggregation.default` line = group-line ).
        WHEN OTHERS.
          IF zcl_acap_vocabulary=>spelled( substring( val = group-name off = 1 ) ) IS NOT INITIAL.
            keep( EXPORTING group       = group
                            places      = zcl_acap_vocabulary=>place-entity && zcl_acap_vocabulary=>place-entity_set
                  CHANGING  annotations = entity-annotations ).
            CONTINUE.
          ENDIF.
          fail( message = |{ group-name } belongs to a field: write it to the right of the field| line = group-line ).
      ENDCASE.
    ENDLOOP.

    entity-singleton = singleton.
    entity-wants_writes = xsdbool( insertable = abap_true OR updatable = abap_true OR deletable = abap_true
                                   OR entity-upsert = abap_true ).
    entity-insertable = xsdbool( read_only = abap_false AND ( insertable = abap_true
                                 OR ( insertable = abap_undefined AND singleton = abap_false ) ) ).
    entity-updatable = xsdbool( read_only = abap_false AND updatable <> abap_false ).
    entity-deletable = xsdbool( read_only = abap_false AND ( deletable = abap_true
                                OR ( deletable = abap_undefined AND singleton = abap_false ) ) ).
  ENDMETHOD.


  METHOD type_at.
    DATA(word) = to_lower( tokens[ pos ] ).
    " many String and array of String, as CAP also writes it
    IF word = `many` AND pos < lines( tokens ).
      result-many = abap_true.
      pos = pos + 1.
    ELSEIF word = `array` AND pos + 1 < lines( tokens ).
      IF to_lower( tokens[ pos + 1 ] ) = `of`.
        result-many = abap_true.
        pos = pos + 2.
      ENDIF.
    ENDIF.
    check_name( name = tokens[ pos ] what = `type` line = line ).
    result-type = tokens[ pos ].
    result-decimals = -1.
    pos = pos + 1.
    IF pos <= lines( tokens ) AND tokens[ pos ] = `(`.
      DATA(digits) = ``.
      WHILE pos < lines( tokens ) AND tokens[ pos ] <> `)`.
        digits = digits && tokens[ pos ].
        pos = pos + 1.
      ENDWHILE.
      FIND PCRE `^\((\d{1,4})(?:,(\d{1,2}))?$` IN digits SUBMATCHES DATA(length) DATA(decimals).
      IF sy-subrc <> 0 OR tokens[ pos ] <> `)`.
        fail( message = |Write: { result-type }(<length>) or { result-type }(<digits>,<decimals>)| line = line ).
      ENDIF.
      pos = pos + 1.
      result-length = CONV i( length ).
      result-decimals = COND #( WHEN decimals IS INITIAL THEN 0 ELSE CONV i( decimals ) ).
    ENDIF.
    IF pos <= lines( tokens ) AND tokens[ pos ] = `[]`.
      result-many = abap_true.
      pos = pos + 1.
    ENDIF.
  ENDMETHOD.


  METHOD check_text.
    LOOP AT group-values INTO DATA(value).
      IF to_lower( value-path ) = `.message`.
        IF value-kind <> zcl_acap_annotation=>kind-text OR value-text IS INITIAL.
          fail( message = |Write: { group-name }.message: '<text>'| line = value-line ).
        ENDIF.
        APPEND VALUE #( field = field annotation = group-name text = value-text line = value-line ) TO entity-check_texts.
        DELETE group-values.
        CONTINUE.
      ENDIF.
      " { $value: [0, 9], message: '...' } means the same
      IF value-path CP `.$value*`.
        value-path = substring( val = value-path off = 7 ).
        MODIFY group-values FROM value.
      ENDIF.
    ENDLOOP.
    IF group-values IS INITIAL.
      fail( message = |{ group-name }.message needs { group-name }| line = group-line ).
    ENDIF.
  ENDMETHOD.


  METHOD uniqueness.
    LOOP AT group-values INTO DATA(value).
      FIND PCRE `^\.(\w+)\[\d+\]$` IN value-path SUBMATCHES DATA(name).
      IF sy-subrc <> 0 OR value-kind <> zcl_acap_annotation=>kind-reference OR NOT matches( val = value-text pcre = `\w+` ).
        fail( message = `Write: @assert.unique.<name>: [ <field>, ... ]` line = value-line ).
      ENDIF.
      READ TABLE entity-uniques ASSIGNING FIELD-SYMBOL(<unique>) WITH KEY name = name.
      IF sy-subrc <> 0.
        APPEND VALUE #( name = name line = value-line ) TO entity-uniques ASSIGNING <unique>.
      ENDIF.
      APPEND value-text TO <unique>-fields.
    ENDLOOP.
  ENDMETHOD.


  METHOD on_field.
    DATA on_insert TYPE string.
    DATA on_update TYPE string.
    DATA(ranged) = abap_false.
    DATA(arrangement) = ``.

    LOOP AT groups INTO DATA(group).
      IF group-name = `@mandatory` OR group-name = `@assert.range` OR group-name = `@assert.format`.
        check_text( EXPORTING field = field CHANGING group = group entity = entity ).
      ENDIF.
      CASE group-name.
        WHEN `@title` OR `@Common.Label` OR `@description` OR `@Core.Description`.
          label( EXPORTING group = group field = field CHANGING labels = entity-labels ).
          CONTINUE.
        WHEN `@Capabilities.InsertRestrictions.Insertable` OR `@Capabilities.UpdateRestrictions.Updatable`
            OR `@Capabilities.DeleteRestrictions.Deletable` OR `@upsert` OR `@odata.singleton` OR `@cds.odata.valuelist`
            OR `@cds.query.limit` OR `@cds.search` OR `@odata.mediaStream` OR `@assert.unique` OR `@auth` OR `@restrict` OR `@requires` OR `@Common.SideEffects`
            OR `@hierarchy` OR `@Aggregation.ApplySupported` OR `@Aggregation.CustomAggregate`.
          fail( message = |{ group-name } is written above the entity line| line = group-line ).
        WHEN `@Common.ValueListWithFixedValues`.
          " below
        WHEN `@Common.ValueList`.
          " below; further value lists have a qualifier
          IF group-qualifier IS NOT INITIAL.
            keep( EXPORTING group = group places = zcl_acap_vocabulary=>place-property field = field
                  CHANGING  annotations = entity-annotations ).
            CONTINUE.
          ENDIF.
        WHEN `@Common.FieldControl`.
          " as in CAP, the fixed values mean the same as @mandatory and @readonly
          IF group-values[ 1 ]-kind = zcl_acap_annotation=>kind-symbol AND group-values[ 1 ]-text = `Mandatory`.
            APPEND field TO entity-required.
            CONTINUE.
          ENDIF.
          IF group-values[ 1 ]-kind = zcl_acap_annotation=>kind-symbol AND group-values[ 1 ]-text = `ReadOnly`
              AND NOT line_exists( entity-virtuals[ name = field ] ).
            APPEND field TO entity-read_only.
          ENDIF.
          keep( EXPORTING group = group places = zcl_acap_vocabulary=>place-property field = field
                CHANGING  annotations = entity-annotations ).
          CONTINUE.
        WHEN OTHERS.
          IF zcl_acap_vocabulary=>spelled( substring( val = group-name off = 1 ) ) IS NOT INITIAL.
            keep( EXPORTING group = group places = zcl_acap_vocabulary=>place-property field = field
                  CHANGING  annotations = entity-annotations ).
            CONTINUE.
          ENDIF.
      ENDCASE.
      IF line_exists( entity-virtuals[ name = field ] ).
        fail( message = |{ group-name }: a virtual property takes a title and a description only| line = group-line ).
      ENDIF.

      CASE group-name.
        WHEN `@readonly` OR `@Core.Computed`.
          IF zcl_acap_annotation=>flag( group ).
            APPEND field TO entity-read_only.
          ENDIF.
        WHEN `@mandatory`.
          IF zcl_acap_annotation=>flag( group ).
            APPEND field TO entity-required.
          ENDIF.
        WHEN `@Core.Immutable`.
          IF zcl_acap_annotation=>flag( group ).
            APPEND field TO entity-immutable.
          ENDIF.
        WHEN `@odata.etag`.
          IF zcl_acap_annotation=>flag( group ).
            IF entity-etag IS NOT INITIAL AND entity-etag <> field.
              fail( message = `An entity has one @odata.etag` line = group-line ).
            ENDIF.
            entity-etag = field.
          ENDIF.
        WHEN `@cds.on.insert` OR `@cds.on.update`.
          DATA(source) = zcl_acap_annotation=>single( group = group hint = `$now or $user` ).
          IF source <> `$now` AND source <> `$user`.
            fail( message = |Write: { group-name }: $now or $user| line = group-line ).
          ENDIF.
          IF group-name = `@cds.on.insert`.
            on_insert = source.
          ELSE.
            on_update = source.
          ENDIF.
        WHEN `@Core.MediaType` OR `@Core.ContentDisposition.Filename`.
          DATA(holder) = zcl_acap_annotation=>single( group = group hint = `<field>` ).
          IF group-values[ 1 ]-kind <> zcl_acap_annotation=>kind-reference.
            fail( message = |Write: { group-name }: <field>| line = group-line ).
          ENDIF.
          check_name( name = holder what = `field` line = group-line ).
          READ TABLE entity-streams ASSIGNING FIELD-SYMBOL(<stream>) WITH KEY field = field.
          IF sy-subrc <> 0.
            APPEND VALUE #( field = field ) TO entity-streams ASSIGNING <stream>.
          ENDIF.
          IF group-name = `@Core.MediaType`.
            <stream>-media_type = to_lower( holder ).
          ELSE.
            <stream>-file_name = to_lower( holder ).
          ENDIF.
        WHEN `@Core.ContentDisposition.Type`.
          DATA(shown) = zcl_acap_annotation=>single( group = group hint = `'inline' or 'attachment'` ).
          IF shown <> `inline` AND shown <> `attachment`.
            fail( message = `Write: @Core.ContentDisposition.Type: 'inline' or 'attachment'` line = group-line ).
          ENDIF.
          READ TABLE entity-streams ASSIGNING <stream> WITH KEY field = field.
          IF sy-subrc <> 0.
            APPEND VALUE #( field = field ) TO entity-streams ASSIGNING <stream>.
          ENDIF.
          <stream>-inline = xsdbool( shown = `inline` ).
        WHEN `@Core.AcceptableMediaTypes`.
          READ TABLE entity-streams ASSIGNING <stream> WITH KEY field = field.
          IF sy-subrc <> 0.
            APPEND VALUE #( field = field ) TO entity-streams ASSIGNING <stream>.
          ENDIF.
          LOOP AT texts( group = group hint = `['type/subtype', 'type/*']` ) INTO DATA(media).
            media = to_lower( media ).
            IF NOT matches( val = media pcre = `\*/\*|[a-z0-9.+\-]+/(\*|[a-z0-9.+\-]+)` ).
              fail( message = |Write: @Core.AcceptableMediaTypes: ['type/subtype', 'type/*']; '{ media }' is neither| line = group-line ).
            ENDIF.
            APPEND media TO <stream>-accept.
          ENDLOOP.
        WHEN `@Validation.Maximum`.
          DATA(limit) = to_upper( zcl_acap_annotation=>single( group = group hint = `'5MB', '500KB' or a number of bytes` ) ).
          IF NOT matches( val = limit pcre = `[1-9][0-9]{0,8}(KB|MB)?` ).
            fail( message = `Write: @Validation.Maximum: '5MB', '500KB' or a number of bytes` line = group-line ).
          ENDIF.
          DATA(factor) = COND int8( WHEN limit CP `*MB` THEN 1048576 WHEN limit CP `*KB` THEN 1024 ELSE 1 ).
          DATA(size) = CONV int8( replace( val = limit pcre = `[KM]B` with = `` ) ) * factor.
          IF size > 2147483647.
            fail( message = `@Validation.Maximum is larger than 2 GB` line = group-line ).
          ENDIF.
          READ TABLE entity-streams ASSIGNING <stream> WITH KEY field = field.
          IF sy-subrc <> 0.
            APPEND VALUE #( field = field ) TO entity-streams ASSIGNING <stream>.
          ENDIF.
          <stream>-max_size = size.
        WHEN `@numberrange`.
          IF entity-number_field IS NOT INITIAL.
            fail( message = `An entity has one @numberrange` line = group-line ).
          ENDIF.
          " the third one is the subobject: a text, or the field that holds it
          DATA(fixed) = group.
          READ TABLE group-values INTO DATA(subobject) INDEX 3.
          IF sy-subrc = 0.
            DELETE fixed-values INDEX 3.
            IF subobject-kind = zcl_acap_annotation=>kind-reference.
              entity-number_sub_field = to_lower( subobject-text ).
            ELSE.
              entity-number_subobject = subobject-text.
            ENDIF.
          ENDIF.
          DATA(parts) = texts( group = fixed hint = `['OBJECT', '01']` ).
          DATA(object) = to_upper( parts[ 1 ] ).
          DATA(interval) = COND string( WHEN lines( parts ) > 1 THEN to_upper( parts[ 2 ] ) ELSE `01` ).
          IF lines( parts ) > 2 OR NOT matches( val = object pcre = `[A-Z][A-Z0-9_]{0,9}` )
              OR NOT matches( val = interval pcre = `[A-Z0-9]{2}` ) OR strlen( entity-number_subobject ) > 6.
            fail( message = `Write: @numberrange: ['OBJECT', '01'] or ['OBJECT', '01', <subobject or field>] (object up to 10 characters, interval 2, subobject 6)`
                  line    = group-line ).
          ENDIF.
          entity-number_field = field.
          entity-number_object = object.
          entity-number_interval = interval.
        WHEN `@assert`.
          APPEND assertion( group = group field = field ) TO entity-asserts.
        WHEN `@assert.target`.
          fail( message = `Write @assert.target behind an association` line = group-line ).
        WHEN `@numberrange.late`.
          IF zcl_acap_annotation=>flag( group ).
            entity-late_field = field.
            entity-late_line = group-line.
          ENDIF.
        WHEN `@Common.Text`.
          " also { $value: <field>, ![@UI.TextArrangement]: #TextOnly }
          DATA(text) = ``.
          LOOP AT group-values INTO DATA(part).
            IF ( part-path IS INITIAL OR part-path = `.$value` ) AND part-kind = zcl_acap_annotation=>kind-reference.
              text = part-text.
            ELSEIF to_lower( part-path ) = `.@ui.textarrangement` AND part-kind = zcl_acap_annotation=>kind-symbol.
              arrangement = part-text.
            ELSE.
              CLEAR text.
              EXIT.
            ENDIF.
          ENDLOOP.
          IF text IS INITIAL OR line_exists( entity-texts[ field = field ] ).
            fail( message = `Write once: @Common.Text: <field>` line = group-line ).
          ENDIF.
          APPEND VALUE #( field = field text = text line = group-line ) TO entity-texts.
        WHEN `@Common.TextArrangement`.
          arrangement = COND #( WHEN lines( group-values ) = 1 AND group-values[ 1 ]-path IS INITIAL
                                     AND group-values[ 1 ]-kind = zcl_acap_annotation=>kind-symbol
                                THEN group-values[ 1 ]-text ELSE `?` ).
        WHEN `@assert.range`.
          " alone it makes the enum binding, with two limits it is a range
          IF lines( group-values ) = 1 AND group-values[ 1 ]-kind = zcl_acap_annotation=>kind-boolean.
            ranged = zcl_acap_annotation=>flag( group ).
            IF ranged = abap_true AND values IS INITIAL.
              fail( message = `@assert.range needs an enum { ... } or the limits [<min>, <max>]` line = group-line ).
            ENDIF.
          ELSE.
            APPEND range( group = group field = field ) TO entity-ranges.
          ENDIF.
        WHEN `@assert.format`.
          IF lines( group-values ) <> 1 OR group-values[ 1 ]-kind <> zcl_acap_annotation=>kind-text
              OR group-values[ 1 ]-text IS INITIAL.
            fail( message = `Write: @assert.format: '<regular expression>'` line = group-line ).
          ENDIF.
          APPEND VALUE #( field = field pattern = group-values[ 1 ]-text line = group-line ) TO entity-formats.
        WHEN `@Common.ValueList`.
          APPEND value_list( group = group field = field ) TO entity-value_lists.
        WHEN `@Common.ValueListWithFixedValues`.
          IF zcl_acap_annotation=>flag( group ).
            APPEND field TO entity-fixed_lists.
          ENDIF.
        WHEN `@Aggregation.default`.
          DATA(method) = COND string( WHEN lines( group-values ) = 1 AND group-values[ 1 ]-path IS INITIAL
                                           AND group-values[ 1 ]-kind = zcl_acap_annotation=>kind-symbol
                                      THEN SWITCH #( to_upper( group-values[ 1 ]-text )
                                                     WHEN `SUM` THEN `sum`
                                                     WHEN `MIN` THEN `min`
                                                     WHEN `MAX` THEN `max`
                                                     WHEN `AVG` THEN `average`
                                                     WHEN `COUNT_DISTINCT` THEN `countdistinct` ) ).
          IF method IS INITIAL OR line_exists( entity-aggregates[ field = field ] ).
            fail( message = `Write once: @Aggregation.default: #SUM, #AVG, #MIN, #MAX or #COUNT_DISTINCT` line = group-line ).
          ENDIF.
          APPEND VALUE #( field = field method = method line = group-line ) TO entity-aggregates.
        WHEN `@Measures.ISOCurrency` OR `@Measures.Unit`.
          DATA(unit) = zcl_acap_annotation=>single( group = group hint = `<field>` ).
          IF group-values[ 1 ]-kind <> zcl_acap_annotation=>kind-reference OR line_exists( entity-units[ field = field ] ).
            fail( message = |Write once: { group-name }: <field>; an amount has a currency or a unit| line = group-line ).
          ENDIF.
          APPEND VALUE #( field = field unit = unit is_currency = xsdbool( group-name = `@Measures.ISOCurrency` )
                          line = group-line ) TO entity-units.
      ENDCASE.
    ENDLOOP.

    IF arrangement IS NOT INITIAL.
      READ TABLE entity-texts ASSIGNING FIELD-SYMBOL(<text>) WITH KEY field = field.
      IF sy-subrc <> 0 OR NOT matches( val = arrangement pcre = `Text(First|Last|Separate|Only)` ).
        fail( message = `Write: @Common.Text: <field> @Common.TextArrangement: #TextFirst, #TextLast, #TextSeparate or #TextOnly`
              line    = group-line ).
      ENDIF.
      <text>-arrangement = arrangement.
    ENDIF.

    IF values IS NOT INITIAL AND line_exists( entity-virtuals[ name = field ] ).
      fail( message = `A virtual property has no enum` line = entity-line ).
    ENDIF.
    " as in CAP an enum is only checked with @assert.range
    IF ranged = abap_true.
      IF line_exists( entity-enums[ field = field ] ).
        fail( message = |The enum of { field } is declared twice| line = group-line ).
      ENDIF.
      APPEND VALUE #( field = field values = values ) TO entity-enums.
    ENDIF.

    IF on_update IS NOT INITIAL AND on_update <> on_insert.
      fail( message = |{ field }: @cds.on.update needs @cds.on.insert with the same value; ACAP fills the field on create too|
            line    = group-line ).
    ENDIF.
    IF on_insert IS NOT INITIAL.
      DATA(stamp) = |{ COND string( WHEN on_update IS INITIAL THEN `created` ELSE `changed` ) }{
                       COND string( WHEN on_insert = `$now` THEN `_at` ELSE `_by` ) }|.
      ASSIGN COMPONENT stamp OF STRUCTURE entity TO FIELD-SYMBOL(<stamp>).
      IF <stamp> IS NOT INITIAL.
        fail( message = |{ field }: { <stamp> } has the same @cds.on annotations; an entity has one such field| line = group-line ).
      ENDIF.
      <stamp> = field.
    ENDIF.
  ENDMETHOD.


  METHOD parse.
    FIELD-SYMBOLS <entity> TYPE zif_acap_model=>ty_decl_entity.
    DATA pending TYPE zcl_acap_annotation=>ty_values.
    DATA right TYPE zcl_acap_annotation=>ty_values.
    DATA values TYPE zif_acap_model=>ty_enum_values.
    DATA tokens TYPE string_table.
    DATA no TYPE i.
    TYPES:
      BEGIN OF ty_child_name,
        entity TYPE string,
        name   TYPE string,
      END OF ty_child_name.
    DATA written TYPE string_table.
    DATA aliases TYPE zif_acap_model=>ty_renames.
    DATA child_names TYPE STANDARD TABLE OF ty_child_name WITH EMPTY KEY.
    DATA drafted TYPE zif_acap_model=>ty_decl_entity.
    DATA param_annotations TYPE zif_acap_model=>ty_annotations.
    DATA text_holder TYPE zif_acap_model=>ty_decl_entity.
    DATA checked TYPE abap_bool.
    DATA checked_text TYPE string.
    DATA needed TYPE string_table.

    DATA(reader) = NEW zcl_acap_annotation( lines ).
    LOOP AT reader->statements( ) INTO DATA(statement).
      CLEAR: tokens, right, values, drafted, param_annotations, checked, checked_text, needed.
      DATA(has_list) = abap_false.
      " annotations before the first word are those of the next entity or operation, those behind it are of the field
      DATA(at) = 1.
      WHILE at <= lines( statement ).
        DATA(token) = statement[ at ]-text.
        IF substring( val = token len = 1 ) = `@`.
          IF tokens IS INITIAL.
            reader->read( EXPORTING tokens = statement CHANGING at = at values = pending ).
          ELSEIF ( to_lower( tokens[ 1 ] ) = `action` OR to_lower( tokens[ 1 ] ) = `function` )
              AND lines( VALUE string_table( FOR open IN tokens WHERE ( table_line = `(` ) ( open ) ) )
                  > lines( VALUE string_table( FOR close IN tokens WHERE ( table_line = `)` ) ( close ) ) ).
            " of a parameter: <name> : <Type> @UI.Hidden
            DATA(colon) = 0.
            LOOP AT tokens TRANSPORTING NO FIELDS WHERE table_line = `:`.
              colon = sy-tabix.
            ENDLOOP.
            IF colon < 2 OR colon = lines( tokens ) OR tokens[ lines( tokens ) ] = `,`.
              fail( message = |Write { token } behind the type of the parameter| line = statement[ at ]-line ).
            ENDIF.
            DATA(of_param) = VALUE zcl_acap_annotation=>ty_values( ).
            reader->read( EXPORTING tokens = statement CHANGING at = at values = of_param ).
            LOOP AT zcl_acap_annotation=>group( of_param ) INTO DATA(param_group).
              param_group-name = SWITCH #( param_group-name WHEN `@title` THEN `@Common.Label` WHEN `@description` THEN `@Core.Description`
                                                            WHEN `@mandatory` THEN `@Common.FieldControl` ELSE param_group-name ).
              IF param_group-name = `@Common.FieldControl` AND zcl_acap_annotation=>kind-boolean = param_group-values[ 1 ]-kind.
                param_group-values = VALUE #( ( kind = zcl_acap_annotation=>kind-symbol text = `Mandatory` line = param_group-line ) ).
              ENDIF.
              IF param_group-name = `@Common.FieldControl` AND param_group-values[ 1 ]-text = `Mandatory`.
                APPEND tokens[ colon - 1 ] TO needed.
              ENDIF.
              keep( EXPORTING group = param_group places = zcl_acap_vocabulary=>place-parameter field = tokens[ colon - 1 ]
                    CHANGING  annotations = param_annotations ).
            ENDLOOP.
          ELSE.
            reader->read( EXPORTING tokens = statement CHANGING at = at values = right ).
          ENDIF.
          CONTINUE.
        ENDIF.
        " the field list of an entity stands behind its table
        IF lines( tokens ) = 6 AND has_list = abap_false AND ( token = `{` OR to_lower( token ) = `excluding` ).
          IF to_lower( tokens[ 1 ] ) = `entity`.
            has_list = abap_true.
            projection( EXPORTING tokens = statement reader = reader CHANGING at = at entity = drafted ).
            CONTINUE.
          ENDIF.
        ENDIF.
        " and where behind it, up to the end of the statement
        IF lines( tokens ) = 6 AND to_lower( token ) = `where` AND at < lines( statement ).
          IF to_lower( tokens[ 1 ] ) = `entity`.
            DATA(condition) = zcl_acap_cql=>condition( VALUE #( FOR one IN statement FROM at + 1 ( one ) ) ).
            drafted-condition = VALUE #( expression = condition-text uses = condition-paths line = statement[ at ]-line ).
            EXIT.
          ENDIF.
        ENDIF.
        IF to_lower( token ) = `enum` AND tokens IS NOT INITIAL AND at < lines( statement ).
          IF statement[ at + 1 ]-text = `{` AND values IS INITIAL.
            values = enum( EXPORTING tokens = statement CHANGING at = at ).
            CONTINUE.
          ENDIF.
        ENDIF.
        IF right IS NOT INITIAL OR values IS NOT INITIAL.
          fail( message = |Unexpected '{ token }' behind the annotations of { tokens[ 1 ] }| line = statement[ at ]-line ).
        ENDIF.
        IF tokens IS INITIAL.
          no = statement[ at ]-line.
        ENDIF.
        APPEND token TO tokens.
        at = at + 1.
      ENDWHILE.
      IF tokens IS INITIAL.
        CONTINUE.
      ENDIF.
      DATA(word) = to_lower( tokens[ 1 ] ).
      " localized <field>, as in CAP; a field may itself be called localized
      DATA(localized) = abap_false.
      IF word = `localized` AND lines( tokens ) > 1.
        IF tokens[ 2 ] <> `,` AND to_lower( tokens[ 2 ] ) <> `as`.
          localized = abap_true.
          DELETE tokens INDEX 1.
          " not one of the words below, whatever the field is called
          word = `localized <field>`.
        ENDIF.
      ENDIF.
      DATA(count) = lines( tokens ).
      " type <Name> { ... }; a field may itself be called type
      IF word = `type` AND count > 3 AND tokens[ 3 ] = `{`.
        word = `type {`.
      ENDIF.
      DATA(above) = zcl_acap_annotation=>group( pending ).
      DATA(beside) = zcl_acap_annotation=>group( right ).
      CLEAR pending.

      DATA(has_side) = xsdbool( beside IS NOT INITIAL OR values IS NOT INITIAL ).
      CASE word.
        WHEN `entity` OR `action` OR `function`.
          IF has_side = abap_true.
            fail( message = COND #( WHEN beside IS INITIAL THEN |An enum belongs to a field|
                                    ELSE |Write { beside[ 1 ]-name } above the { word } line| ) line = no ).
          ENDIF.
        WHEN `service` OR `composition` OR `association`.
          " only terms of the UI vocabulary, which are taken out here
          IF word = `service`.
            LOOP AT above INTO DATA(own).
              IF own-name = `@requires`.
                result-requires = requirements( own ).
                DELETE above.
              ELSEIF zcl_acap_vocabulary=>spelled( substring( val = own-name off = 1 ) ) IS NOT INITIAL.
                keep( EXPORTING group = own places = zcl_acap_vocabulary=>place-service CHANGING annotations = result-annotations ).
                DELETE above.
              ENDIF.
            ENDLOOP.
          ELSEIF result-entities IS NOT INITIAL AND count > 1.
            LOOP AT beside INTO own.
              IF own-name = `@assert.target` AND word = `association`.
                CLEAR text_holder.
                check_text( EXPORTING field = tokens[ 2 ] CHANGING group = own entity = text_holder ).
                checked = zcl_acap_annotation=>flag( own ).
                checked_text = VALUE #( text_holder-check_texts[ 1 ]-text OPTIONAL ).
                DELETE beside.
                CONTINUE.
              ENDIF.
              IF zcl_acap_vocabulary=>spelled( substring( val = own-name off = 1 ) ) IS NOT INITIAL.
                keep( EXPORTING group = own places = zcl_acap_vocabulary=>place-navigation field = tokens[ 2 ]
                      CHANGING  annotations = result-entities[ lines( result-entities ) ]-annotations ).
                DELETE beside.
              ENDIF.
            ENDLOOP.
            has_side = xsdbool( beside IS NOT INITIAL OR values IS NOT INITIAL ).
          ENDIF.
          IF above IS NOT INITIAL OR has_side = abap_true.
            fail( message = |{ COND string( WHEN above IS NOT INITIAL THEN above[ 1 ]-name
                                            WHEN beside IS NOT INITIAL THEN beside[ 1 ]-name
                                            ELSE `enum` ) } cannot annotate { word }|
                  line    = COND #( WHEN above IS NOT INITIAL THEN above[ 1 ]-line ELSE no ) ).
          ENDIF.
        WHEN OTHERS.
          IF above IS NOT INITIAL.
            fail( message = |Write { above[ 1 ]-name } to the right of the field| line = above[ 1 ]-line ).
          ENDIF.
      ENDCASE.
      IF word <> `service` AND word <> `entity` AND word <> `action` AND word <> `function` AND word <> `type {`.
        IF result-entities IS INITIAL.
          fail( message = |'{ tokens[ 1 ] }' must come after an entity| line = no ).
        ENDIF.
        ASSIGN result-entities[ lines( result-entities ) ] TO <entity>.
      ENDIF.

      CASE word.
        WHEN `service`.
          IF count <> 2.
            fail( message = `Write: service <Name>` line = no ).
          ENDIF.
          IF result-name IS NOT INITIAL.
            fail( message = `There is already a service` line = no ).
          ENDIF.
          check_name( name = tokens[ 2 ] what = `service` line = no ).
          result-name = tokens[ 2 ].

        WHEN `entity`.
          IF result-name IS INITIAL.
            fail( message = `Declare the service first` line = no ).
          ENDIF.
          " as CAP writes it: entity Name as projection on source
          IF count <> 6 OR to_lower( tokens[ 3 ] ) <> `as` OR to_lower( tokens[ 4 ] ) <> `projection`
              OR to_lower( tokens[ 5 ] ) <> `on`.
            fail( message = `Write: entity <Name> as projection on <table entity> [{ <field>, ... }] [excluding { <field>, ... }] [where <condition>]` line = no ).
          ENDIF.
          DATA(source_name) = tokens[ 6 ].
          check_name( name = tokens[ 2 ] what = `entity` line = no ).
          check_name( name = source_name what = `table entity` line = no ).
          IF line_exists( result-entities[ name = tokens[ 2 ] ] ).
            fail( message = |Entity { tokens[ 2 ] } is declared twice| line = no ).
          ENDIF.
          drafted-name = tokens[ 2 ].
          drafted-source = to_lower( source_name ).
          drafted-line = no.
          INSERT drafted INTO TABLE result-entities.
          ASSIGN result-entities[ lines( result-entities ) ] TO <entity>.
          on_entity( EXPORTING groups = above CHANGING entity = <entity> ).

        WHEN `action` OR `function`.
          DATA(syntax) = |Write: { word } <Name> [on <Entity>[]] ( <param> : <Type>, ... ) [returns <Type>[]]|.
          IF result-name IS INITIAL.
            fail( message = `Declare the service first` line = no ).
          ENDIF.
          IF count < 4.
            fail( message = syntax line = no ).
          ENDIF.
          check_name( name = tokens[ 2 ] what = word line = no ).
          DATA(operation) = VALUE zif_acap_model=>ty_operation( name = tokens[ 2 ]
                                                                is_function = xsdbool( word = `function` )
                                                                line = no ).
          DATA(pos) = 3.
          IF to_lower( tokens[ pos ] ) = `on`.
            IF pos + 1 > count.
              fail( message = syntax line = no ).
            ENDIF.
            check_name( name = tokens[ pos + 1 ] what = `entity` line = no ).
            operation-entity = tokens[ pos + 1 ].
            pos = pos + 2.
            IF pos <= count AND tokens[ pos ] = `[]`.
              operation-collection = abap_true.
              pos = pos + 1.
            ENDIF.
          ENDIF.
          IF pos > count OR tokens[ pos ] <> `(`.
            fail( message = |{ syntax }; the parameter list in parentheses is needed, also an empty one| line = no ).
          ENDIF.
          pos = pos + 1.
          WHILE pos <= count AND tokens[ pos ] <> `)`.
            IF pos + 2 > count OR tokens[ pos + 1 ] <> `:`.
              fail( message = |Write each parameter as <name> : <Type>| line = no ).
            ENDIF.
            DATA(param_name) = tokens[ pos ].
            check_name( name = param_name what = `parameter` line = no ).
            IF line_exists( operation-params[ name = param_name ] ).
              fail( message = |Parameter { param_name } is declared twice| line = no ).
            ENDIF.
            pos = pos + 2.
            DATA(param) = type_at( EXPORTING tokens = tokens line = no CHANGING pos = pos ).
            param-name = param_name.
            param-mandatory = xsdbool( line_exists( needed[ table_line = param_name ] ) ).
            APPEND param TO operation-params.
            IF pos <= count AND tokens[ pos ] = `,`.
              pos = pos + 1.
            ENDIF.
          ENDWHILE.
          IF pos > count.
            fail( message = |{ syntax }; the parameter list is not closed| line = no ).
          ENDIF.
          pos = pos + 1.
          IF pos <= count.
            IF to_lower( tokens[ pos ] ) <> `returns` OR pos + 1 > count.
              fail( message = syntax line = no ).
            ENDIF.
            pos = pos + 1.
            operation-result = type_at( EXPORTING tokens = tokens line = no CHANGING pos = pos ).
            operation-returns = operation-result-type.
            operation-returns_many = operation-result-many.
            IF pos <= count.
              fail( message = |Unexpected '{ tokens[ pos ] }' after returns| line = no ).
            ENDIF.
          ENDIF.
          IF line_exists( result-operations[ name = operation-name ] ).
            fail( message = |{ word } { operation-name } is declared twice| line = no ).
          ENDIF.
          operation-annotations = param_annotations.
          LOOP AT above INTO DATA(annotation).
            annotation-name = SWITCH #( annotation-name WHEN `@title` THEN `@Common.Label` WHEN `@description` THEN `@Core.Description`
                                                        ELSE annotation-name ).
            IF zcl_acap_vocabulary=>spelled( substring( val = annotation-name off = 1 ) ) IS NOT INITIAL.
              keep( EXPORTING group = annotation places = zcl_acap_vocabulary=>place-operation
                    CHANGING  annotations = operation-annotations ).
              CONTINUE.
            ENDIF.
            IF annotation-name = `@requires`.
              operation-requires = requirements( annotation ).
              CONTINUE.
            ENDIF.
            IF annotation-name = `@restrict`.
              fail( message = |An { word } takes @requires: 'OBJECT FIELD=VALUE'; for conditions on the row, grant { operation-name } in @restrict of the entity|
                    line    = annotation-line ).
            ENDIF.
            IF annotation-name <> `@Common.SideEffects`.
              fail( message = |{ annotation-name } cannot annotate { word }| line = annotation-line ).
            ENDIF.
            APPEND side_effect( annotation ) TO operation-side_effects.
          ENDLOOP.
          APPEND operation TO result-operations.

        WHEN `type {`.
          DATA(type) = VALUE zif_acap_model=>ty_type( name = tokens[ 2 ] line = no ).
          check_name( name = type-name what = `type` line = no ).
          IF line_exists( result-types[ name = type-name ] ).
            fail( message = |Type { type-name } is declared twice| line = no ).
          ENDIF.
          pos = 4.
          WHILE pos <= count AND tokens[ pos ] <> `}`.
            IF pos + 2 > count OR tokens[ pos + 1 ] <> `:`.
              fail( message = |Write each field of { type-name } as <name> : <Type>;| line = no ).
            ENDIF.
            DATA(type_field) = tokens[ pos ].
            check_name( name = type_field what = `field` line = no ).
            IF line_exists( type-fields[ name = type_field ] ).
              fail( message = |{ type_field } is in { type-name } twice| line = no ).
            ENDIF.
            pos = pos + 2.
            param = type_at( EXPORTING tokens = tokens line = no CHANGING pos = pos ).
            param-name = type_field.
            APPEND param TO type-fields.
            IF pos <= count AND ( tokens[ pos ] = `;` OR tokens[ pos ] = `,` ).
              pos = pos + 1.
            ENDIF.
          ENDWHILE.
          IF pos <> count OR type-fields IS INITIAL.
            fail( message = `Write: type <Name> { <field> : <Type>; ... }` line = no ).
          ENDIF.
          APPEND type TO result-types.

        WHEN `key`.
          DATA(keys) = names( EXPORTING tokens = tokens from = 2 what = `key field` line = no
                             IMPORTING spellings = written aliases = aliases ).
          add_names( EXPORTING spellings = written aliases = aliases line = no CHANGING entity = <entity> ).
          LOOP AT keys INTO DATA(key_field).
            " it may be marked in the field list as well
            IF NOT line_exists( <entity>-keys[ table_line = key_field ] ).
              APPEND key_field TO <entity>-keys.
            ENDIF.
          ENDLOOP.
          IF has_side = abap_true.
            IF lines( keys ) > 1.
              fail( message = `Write one field per line to annotate it` line = no ).
            ENDIF.
            on_field( EXPORTING groups = beside field = keys[ 1 ] values = values CHANGING entity = <entity> ).
          ENDIF.

        WHEN `composition` OR `association`.
          " Children : Nodes[] on ...: any number of targets; without [] one
          DATA(many) = abap_false.
          IF count >= 5 AND tokens[ 5 ] = `[]`.
            many = abap_true.
            DELETE tokens INDEX 5.
            count = count - 1.
          ENDIF.
          IF count < 8 OR tokens[ 3 ] <> `:` OR to_lower( tokens[ 5 ] ) <> `on`.
            fail( message = |Write: { word } <Name> : <entity> on <field> = <field>| line = no ).
          ENDIF.
          check_name( name = tokens[ 2 ] what = word line = no ).
          check_name( name = tokens[ 4 ] what = `entity` line = no ).
          DATA(composition) = VALUE zif_acap_model=>ty_composition( name = tokens[ 2 ] target = tokens[ 4 ] line = no
                                                                    many = many owned = xsdbool( word = `composition` )
                                                                    checked = checked checked_text = checked_text ).
          IF checked = abap_true AND many = abap_true.
            fail( message = `@assert.target is for an association to one entity` line = no ).
          ENDIF.
          DATA(index) = 6.
          WHILE index <= count.
            IF index + 2 > count OR tokens[ index + 1 ] <> `=`.
              fail( message = `Write each link as <parent field> = <child field>` line = no ).
            ENDIF.
            check_name( name = tokens[ index ] what = `field` line = no ).
            check_name( name = tokens[ index + 2 ] what = `field` line = no ).
            INSERT VALUE #( parent_field = to_lower( tokens[ index ] )
                            child_field  = to_lower( tokens[ index + 2 ] ) ) INTO TABLE composition-links.
            APPEND tokens[ index ] TO <entity>-spellings.
            APPEND VALUE #( entity = tokens[ 4 ] name = tokens[ index + 2 ] ) TO child_names.
            index = index + 3.
            IF index <= count.
              IF tokens[ index ] <> `,`.
                fail( message = |Expected a comma before '{ tokens[ index ] }'| line = no ).
              ENDIF.
              index = index + 1.
              IF index > count.
                fail( message = `The link list ends with a comma` line = no ).
              ENDIF.
            ENDIF.
          ENDWHILE.
          IF word = `association`.
            INSERT composition INTO TABLE <entity>-associations.
          ELSE.
            INSERT composition INTO TABLE <entity>-compositions.
          ENDIF.

        WHEN `virtual`.
          " not in the table: a property with its type, filled by an after read handler
          IF count <> 4 OR tokens[ 3 ] <> `:`.
            fail( message = `Write: virtual <name> : <Type>` line = no ).
          ENDIF.
          check_name( name = tokens[ 2 ] what = `virtual property` line = no ).
          check_name( name = tokens[ 4 ] what = `type` line = no ).
          IF line_exists( <entity>-virtuals[ name = to_lower( tokens[ 2 ] ) ] ).
            fail( message = |Virtual property { tokens[ 2 ] } is declared twice| line = no ).
          ENDIF.
          APPEND VALUE #( name = to_lower( tokens[ 2 ] ) type = tokens[ 4 ] ) TO <entity>-virtuals.
          APPEND tokens[ 2 ] TO <entity>-listed.
          IF has_side = abap_true.
            on_field( EXPORTING groups = beside field = to_lower( tokens[ 2 ] ) values = values CHANGING entity = <entity> ).
          ENDIF.

        WHEN OTHERS.
          " a field of the table, listed to annotate it, to rename it or to say its capitals
          IF count > 1.
            IF tokens[ 2 ] <> `,` AND to_lower( tokens[ 2 ] ) <> `as`.
              fail( message = |Unknown statement '{ tokens[ 1 ] }'| line = no ).
            ENDIF.
          ENDIF.
          DATA(fields) = names( EXPORTING tokens = tokens from = 1 what = `field` line = no
                                IMPORTING spellings = written aliases = aliases ).
          add_names( EXPORTING spellings = written aliases = aliases line = no CHANGING entity = <entity> ).
          IF localized = abap_true.
            APPEND LINES OF fields TO <entity>-localized.
          ENDIF.
          IF has_side = abap_true.
            IF lines( fields ) > 1.
              fail( message = `Write one field per line to annotate it` line = no ).
            ENDIF.
            on_field( EXPORTING groups = beside field = fields[ 1 ] values = values CHANGING entity = <entity> ).
          ENDIF.
      ENDCASE.
    ENDLOOP.
    IF pending IS NOT INITIAL.
      above = zcl_acap_annotation=>group( pending ).
      fail( message = |{ above[ 1 ]-name } annotates nothing| line = above[ 1 ]-line ).
    ENDIF.
    LOOP AT child_names INTO DATA(child_name).
      READ TABLE result-entities ASSIGNING <entity> WITH KEY name = child_name-entity.
      IF sy-subrc = 0.
        APPEND child_name-name TO <entity>-spellings.
      ENDIF.
    ENDLOOP.

    IF result-name IS INITIAL.
      fail( message = `The declaration has no service line` line = 0 ).
    ENDIF.
    IF result-entities IS INITIAL.
      fail( message = `The declaration has no entity` line = 0 ).
    ENDIF.
  ENDMETHOD.

ENDCLASS.
