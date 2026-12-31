"! Reads the text of a service declaration: cuts it into statements and reads annotations written as in CAP.
"! What an annotation means is decided by ZCL_ACAP_PARSER
CLASS zcl_acap_annotation DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES:
      "! A word, a quoted text (with its quotes) or a sign; offset and length: where it stands in the whole text
      BEGIN OF ty_token,
        text   TYPE string,
        line   TYPE i,
        offset TYPE i,
        length TYPE i,
      END OF ty_token,
      ty_tokens     TYPE STANDARD TABLE OF ty_token WITH EMPTY KEY,
      ty_statements TYPE STANDARD TABLE OF ty_tokens WITH EMPTY KEY,

      "! One value of an annotation. Records and lists are flattened: path is Common.ValueList.Parameters[1].Label
      BEGIN OF ty_value,
        path TYPE string,
        kind TYPE string,
        text TYPE string,
        line TYPE i,
      END OF ty_value,
      ty_values TYPE STANDARD TABLE OF ty_value WITH EMPTY KEY,

      "! The values of one annotation. name: with its at sign, capitals as in CAP; the paths start behind the name, as written
      BEGIN OF ty_group,
        name      TYPE string,
        qualifier TYPE string,
        values    TYPE ty_values,
        line      TYPE i,
      END OF ty_group,
      ty_groups TYPE STANDARD TABLE OF ty_group WITH EMPTY KEY.

    CONSTANTS:
      BEGIN OF kind,
        boolean    TYPE string VALUE `boolean`,
        text       TYPE string VALUE `text`,
        number     TYPE string VALUE `number`,
        symbol     TYPE string VALUE `symbol`,
        reference  TYPE string VALUE `reference`,
        "! What stands between parentheses, as written
        expression TYPE string VALUE `expression`,
        "! null (the text is then null), or an empty list or record
        nothing    TYPE string VALUE `nothing`,
      END OF kind.

    METHODS constructor
      IMPORTING lines TYPE string_table.

    "! A statement ends with its line or a semicolon; an open bracket carries it on to the next line.
    "! Comments (two slashes) are left out
    METHODS statements
      RETURNING VALUE(result) TYPE ty_statements
      RAISING   zcx_acap_declaration.

    "! Reads the annotation (or the list of them in parentheses) at position at and moves at behind it
    METHODS read
      IMPORTING tokens TYPE ty_tokens
      CHANGING  at     TYPE i
                values TYPE ty_values
      RAISING   zcx_acap_declaration.

    "! The values by annotation, in the order written. An unknown or replaced name is an error
    CLASS-METHODS group
      IMPORTING values        TYPE ty_values
      RETURNING VALUE(result) TYPE ty_groups
      RAISING   zcx_acap_declaration.

    "! A flag: true when written without a value
    CLASS-METHODS flag
      IMPORTING group         TYPE ty_group
      RETURNING VALUE(result) TYPE abap_bool
      RAISING   zcx_acap_declaration.

    "! The one value of an annotation that is no list and no record
    CLASS-METHODS single
      IMPORTING group         TYPE ty_group
                hint          TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_name,
        lower TYPE string,
        name  TYPE string,
      END OF ty_name,
      ty_names TYPE HASHED TABLE OF ty_name WITH UNIQUE KEY lower.

    DATA source TYPE string.
    DATA tokens TYPE ty_tokens.
    DATA position TYPE i.

    CLASS-DATA known TYPE ty_names.

    "! Fills known once
    CLASS-METHODS load_names.
    "! What to write instead of a name that is none in ACAP but close to one; empty if there is nothing close
    CLASS-METHODS instead_of
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS fail
      IMPORTING message TYPE string
                line    TYPE i
      RAISING   zcx_acap_declaration.
    "! The text of the token at the position; empty behind the last one
    METHODS peek
      RETURNING VALUE(result) TYPE string.
    METHODS line_here
      RETURNING VALUE(result) TYPE i.
    "! An annotation name was read: its qualifier and value follow
    METHODS entry
      IMPORTING path   TYPE string
      CHANGING  values TYPE ty_values
      RAISING   zcx_acap_declaration.
    "! The names with values up to the closing sign
    METHODS members
      IMPORTING prefix TYPE string
                close  TYPE string
      CHANGING  values TYPE ty_values
      RAISING   zcx_acap_declaration.
    METHODS value
      IMPORTING path   TYPE string
      CHANGING  values TYPE ty_values
      RAISING   zcx_acap_declaration.
ENDCLASS.



CLASS zcl_acap_annotation IMPLEMENTATION.

  METHOD fail.
    RAISE EXCEPTION NEW zcx_acap_declaration( message = message line = line ).
  ENDMETHOD.


  METHOD constructor.
    source = concat_lines_of( table = lines sep = cl_abap_char_utilities=>newline ).
  ENDMETHOD.


  METHOD statements.
    DATA statement TYPE ty_tokens.
    DATA line TYPE i VALUE 1.
    DATA depth TYPE i.
    DATA opened TYPE ty_token.
    " in this order: comment, quoted text, annotation, word or number, empty list, two-sign operator, line end, any sign
    " ![@UI.Hidden] annotates a record, as in CAP; @UI.Hidden is the same
    FIND ALL OCCURRENCES OF PCRE
      `!\[@[\w.]+(?:\#\w+)?\]|//[^\n]*|'[^'\n]*(?:''[^'\n]*)*'|@[\w$]+(?:\.@?[\w$]+)*|-?[\w$]+(?:\.[\w$]+)*|\[[ ]*\]|<=|>=|<>|!=|\n|[^\s]`
      IN source RESULTS DATA(found).
    LOOP AT found INTO DATA(hit).
      DATA(token) = VALUE ty_token( text   = substring( val = source off = hit-offset len = hit-length )
                                    line   = line
                                    offset = hit-offset
                                    length = hit-length ).
      IF token-text = cl_abap_char_utilities=>newline.
        line = line + 1.
        IF depth = 0 AND statement IS NOT INITIAL.
          APPEND statement TO result.
          CLEAR statement.
        ENDIF.
        CONTINUE.
      ENDIF.
      IF hit-length >= 2 AND substring( val = token-text len = 2 ) = `//`.
        " an annotation behind // would be ignored without a word, a restrict too
        IF matches( val = token-text pcre = `//\s*@.*` ).
          fail( message = `Write annotations without //` line = line ).
        ENDIF.
        CONTINUE.
      ENDIF.
      CASE token-text.
        WHEN `'`.
          fail( message = `A quote is not closed` line = line ).
        WHEN `(` OR `[` OR `{`.
          IF depth = 0.
            opened = token.
          ENDIF.
          depth = depth + 1.
        WHEN `)` OR `]` OR `}`.
          depth = depth - 1.
          IF depth < 0.
            fail( message = |'{ token-text }' closes nothing| line = line ).
          ENDIF.
        WHEN `;`.
          IF depth = 0.
            IF statement IS NOT INITIAL.
              APPEND statement TO result.
              CLEAR statement.
            ENDIF.
            CONTINUE.
          ENDIF.
        WHEN OTHERS.
          IF hit-length > 1 AND substring( val = token-text len = 1 ) = `[`.
            token-text = `[]`.
          ELSEIF hit-length > 3 AND substring( val = token-text len = 2 ) = `![`.
            token-text = substring( val = token-text off = 2 len = hit-length - 3 ).
          ENDIF.
      ENDCASE.
      APPEND token TO statement.
    ENDLOOP.
    IF depth > 0.
      fail( message = |'{ opened-text }' is not closed| line = opened-line ).
    ENDIF.
    IF statement IS NOT INITIAL.
      APPEND statement TO result.
    ENDIF.
  ENDMETHOD.


  METHOD peek.
    IF position <= lines( tokens ).
      result = tokens[ position ]-text.
    ENDIF.
  ENDMETHOD.


  METHOD line_here.
    result = tokens[ nmin( val1 = position val2 = lines( tokens ) ) ]-line.
  ENDMETHOD.


  METHOD read.
    me->tokens = tokens.
    position = at + 1.
    DATA(name) = tokens[ at ]-text.
    IF name = `@`.
      IF peek( ) <> `(`.
        fail( message = `Write a name or ( right after @` line = line_here( ) ).
      ENDIF.
      position = position + 1.
      members( EXPORTING prefix = `` close = `)` CHANGING values = values ).
    ELSE.
      entry( EXPORTING path = substring( val = name off = 1 ) CHANGING values = values ).
    ENDIF.
    at = position.
  ENDMETHOD.


  METHOD entry.
    DATA(full) = path.
    DATA(line) = tokens[ position - 1 ]-line.
    IF peek( ) = `#`.
      position = position + 1.
      IF NOT matches( val = peek( ) pcre = `\w+` ).
        fail( message = |Write a name after # of { path }| line = line ).
      ENDIF.
      full = |{ path }#{ peek( ) }|.
      position = position + 1.
    ENDIF.
    IF peek( ) = `:`.
      position = position + 1.
      value( EXPORTING path = full CHANGING values = values ).
    ELSE.
      APPEND VALUE #( path = full kind = kind-boolean text = `true` line = line ) TO values.
    ENDIF.
  ENDMETHOD.


  METHOD members.
    IF peek( ) = close.
      position = position + 1.
      APPEND VALUE #( path = prefix kind = kind-nothing line = line_here( ) ) TO values.
      RETURN.
    ENDIF.
    DO.
      DATA(name) = peek( ).
      IF NOT matches( val = name pcre = `[\w$]+(?:\.@?[\w$]+)*|@\w+\.\w+(?:\#\w+)?` ).
        fail( message = |Expected a name, not '{ name }'| line = line_here( ) ).
      ENDIF.
      position = position + 1.
      entry( EXPORTING path = COND #( WHEN prefix IS INITIAL THEN name ELSE |{ prefix }.{ name }| ) CHANGING values = values ).
      DATA(next) = peek( ).
      IF next = `,`.
        position = position + 1.
        next = peek( ).
      ELSEIF next <> close.
        fail( message = |Expected , or { close }, not '{ next }'| line = line_here( ) ).
      ENDIF.
      IF next = close.
        position = position + 1.
        RETURN.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD value.
    DATA(text) = peek( ).
    DATA(line) = line_here( ).
    IF text IS INITIAL.
      fail( message = |@{ path } has no value after the colon| line = line ).
    ENDIF.
    DATA(start) = position.
    position = position + 1.
    CASE substring( val = text len = 1 ).
      WHEN `[`.
        IF text = `[]`.
          APPEND VALUE #( path = path kind = kind-nothing line = line ) TO values.
          RETURN.
        ENDIF.
        DATA(index) = 0.
        DO.
          index = index + 1.
          value( EXPORTING path = |{ path }[{ index }]| CHANGING values = values ).
          DATA(next) = peek( ).
          IF next = `,`.
            position = position + 1.
            next = peek( ).
          ELSEIF next <> `]`.
            fail( message = |Expected , or ], not '{ next }'| line = line_here( ) ).
          ENDIF.
          IF next = `]`.
            position = position + 1.
            RETURN.
          ENDIF.
        ENDDO.
      WHEN `{`.
        members( EXPORTING prefix = path close = `}` CHANGING values = values ).
      WHEN `(`.
        " an expression: kept as it is written
        DATA(depth) = 1.
        WHILE depth > 0.
          CASE peek( ).
            WHEN `(`.
              depth = depth + 1.
            WHEN `)`.
              depth = depth - 1.
          ENDCASE.
          position = position + 1.
        ENDWHILE.
        DATA(from) = tokens[ start ]-offset + 1.
        DATA(raw) = substring( val = source off = from len = tokens[ position - 1 ]-offset - from ).
        " a comment would hide what follows it once this is one line; // in quotes is text
        raw = replace( val = raw pcre = `('[^'\n]*')|//[^\n]*` with = `$1` occ = 0 ).
        raw = condense( val = replace( val = raw sub = cl_abap_char_utilities=>newline with = ` ` occ = 0 ) from = `` ).
        APPEND VALUE #( path = path kind = kind-expression text = raw line = line ) TO values.
      WHEN `'`.
        text = replace( val = substring( val = text off = 1 len = strlen( text ) - 2 ) sub = `''` with = `'` occ = 0 ).
        APPEND VALUE #( path = path kind = kind-text text = text line = line ) TO values.
      WHEN `#`.
        APPEND VALUE #( path = path kind = kind-symbol text = peek( ) line = line ) TO values.
        position = position + 1.
      WHEN OTHERS.
        IF text = `true` OR text = `false`.
          APPEND VALUE #( path = path kind = kind-boolean text = text line = line ) TO values.
        ELSEIF text = `null`.
          APPEND VALUE #( path = path kind = kind-nothing text = text line = line ) TO values.
        ELSEIF matches( val = text pcre = `-?[0-9]+(?:\.[0-9]+)?` ).
          APPEND VALUE #( path = path kind = kind-number text = text line = line ) TO values.
        ELSEIF matches( val = text pcre = `[A-Za-z_$][\w$]*(?:\.[\w$]+)*` ).
          APPEND VALUE #( path = path kind = kind-reference text = text line = line ) TO values.
        ELSE.
          fail( message = |'{ text }' is no value for @{ path }| line = line ).
        ENDIF.
    ENDCASE.
  ENDMETHOD.


  METHOD load_names.
    IF known IS INITIAL.
      DATA(spelled) = VALUE string_table(
        ( `readonly` ) ( `mandatory` ) ( `title` ) ( `description` ) ( `restrict` ) ( `requires` ) ( `auth` ) ( `upsert` ) ( `hierarchy` )
        ( `numberrange.late` ) ( `numberrange` ) ( `assert.range` ) ( `assert.format` )
        ( `assert` ) ( `assert.target` ) ( `assert.unique` ) ( `cds.on.insert` ) ( `cds.on.update` ) ( `cds.search` )
        ( `cds.query.limit` ) ( `cds.odata.valuelist` ) ( `odata.etag` ) ( `odata.singleton` ) ( `Core.Computed` )
        ( `odata.draft.enabled` ) ( `odata.draft.table` ) ( `odata.mediaStream` )
        ( `Core.Immutable` ) ( `Core.Description` ) ( `Core.MediaType` ) ( `Core.ContentDisposition.Filename` ) ( `Core.ContentDisposition.Type` )
        ( `Core.AcceptableMediaTypes` ) ( `Validation.Maximum` ) ( `Common.Label` ) ( `Common.Text` ) ( `Common.TextArrangement` ) ( `Common.ValueList` )
        ( `Common.ValueListWithFixedValues` ) ( `Common.SideEffects` )
        ( `Aggregation.ApplySupported` ) ( `Aggregation.CustomAggregate` ) ( `Aggregation.default` )
        ( `Measures.ISOCurrency` ) ( `Measures.Unit` )
        ( `Capabilities.InsertRestrictions.Insertable` ) ( `Capabilities.UpdateRestrictions.Updatable` )
        ( `Capabilities.DeleteRestrictions.Deletable` ) ).
      known = VALUE #( FOR one IN spelled ( lower = to_lower( one ) name = `@` && one ) ).
    ENDIF.
  ENDMETHOD.


  METHOD instead_of.
    result = SWITCH #( name
      WHEN `insertable` OR `updatable` OR `deletable` THEN `nothing: writes are allowed unless @readonly or @Capabilities forbids them`
      WHEN `required`    THEN `@mandatory`
      WHEN `immutable`   THEN `@Core.Immutable`
      WHEN `createdat`   THEN `@cds.on.insert: $now`
      WHEN `createdby`   THEN `@cds.on.insert: $user`
      WHEN `changedat`   THEN `@cds.on.insert: $now @cds.on.update: $now`
      WHEN `changedby`   THEN `@cds.on.insert: $user @cds.on.update: $user`
      WHEN `etag`        THEN `@odata.etag`
      WHEN `singleton`   THEN `@odata.singleton`
      WHEN `maxpagesize` THEN `@cds.query.limit: <number>`
      WHEN `searchable`  THEN `@cds.search: { <field>, ... } above the entity`
      WHEN `mediatype`   THEN `@Core.MediaType: <field>`
      WHEN `filename`    THEN `@Core.ContentDisposition.Filename: <field>`
      WHEN `accept`      THEN `@Core.AcceptableMediaTypes: ['type/subtype', ...]`
      WHEN `maxsize`     THEN `@Validation.Maximum: '5MB'`
      WHEN `enum`        THEN `<field> @assert.range enum { Name = 'code'; ... }`
      WHEN `virtual`     THEN `virtual <name> : <Type>`
      WHEN `draft.table` THEN `@odata.draft.table: <database table>`
      WHEN `texts`       THEN `<Association>.<field> as <name> in the field list, with localized <field> in the entity of the codes`
      ELSE `` ).
  ENDMETHOD.


  METHOD group.
    " the name in front of the value before, as written
    DATA before TYPE string.
    DATA name TYPE string.
    load_names( ).
    LOOP AT values INTO DATA(value).
      DATA(path) = to_lower( value-path ).
      DATA(rest) = ``.
      DATA(length) = strlen( before ).
      " most values are items of the same list
      IF length > 0 AND strlen( value-path ) > length AND substring( val = value-path len = length ) = before
          AND substring( val = value-path off = length len = 1 ) = `[`.
        rest = substring( val = value-path off = length ).
      ELSE.
        CLEAR name.
        " the longest name that the path starts with
        DATA(front) = path.
        DO.
          READ TABLE known REFERENCE INTO DATA(one) WITH TABLE KEY lower = front.
          IF sy-subrc = 0.
            name = one->name.
            rest = substring( val = value-path off = strlen( front ) ).
            EXIT.
          ENDIF.
          DATA(cut) = find( val = front pcre = `[.\[#][^.\[#]*$` ).
          IF cut < 0.
            EXIT.
          ENDIF.
          front = substring( val = front len = cut ).
        ENDDO.
        IF name IS INITIAL.
          " a term of the UI vocabulary, or of one that it leads to
          DATA(term) = zcl_acap_vocabulary=>spelled( value-path ).
          IF term IS NOT INITIAL.
            name = `@` && term.
            rest = substring( val = value-path off = strlen( term ) ).
          ENDIF.
        ENDIF.
        before = substring( val = value-path len = strlen( value-path ) - strlen( rest ) ).
      ENDIF.
      IF name IS INITIAL.
        DATA(instead) = instead_of( path ).
        fail( message = COND #( WHEN instead IS INITIAL THEN |Unknown annotation '@{ value-path }'|
                                ELSE |@{ value-path } is now written { instead }| )
              line    = value-line ).
      ENDIF.
      DATA(qualifier) = ``.
      IF rest IS NOT INITIAL AND substring( val = rest len = 1 ) = `#`.
        " with its capitals, up to the next step of the path
        DATA(tail) = substring( val = value-path off = strlen( value-path ) - strlen( rest ) + 1 ).
        FIND PCRE `^\w+` IN tail MATCH LENGTH DATA(size).
        qualifier = substring( val = tail len = size ).
        rest = substring( val = rest off = size + 1 ).
      ENDIF.
      READ TABLE result ASSIGNING FIELD-SYMBOL(<group>) WITH KEY name = name qualifier = qualifier.
      IF sy-subrc <> 0.
        APPEND VALUE #( name = name qualifier = qualifier line = value-line ) TO result ASSIGNING <group>.
      ENDIF.
      APPEND VALUE #( path = rest kind = value-kind text = value-text line = value-line ) TO <group>-values.
    ENDLOOP.
  ENDMETHOD.


  METHOD flag.
    IF lines( group-values ) <> 1 OR group-values[ 1 ]-path IS NOT INITIAL OR group-values[ 1 ]-kind <> kind-boolean.
      fail( message = |{ group-name } is true or false, and written once| line = group-line ).
    ENDIF.
    result = xsdbool( group-values[ 1 ]-text = `true` ).
  ENDMETHOD.


  METHOD single.
    IF lines( group-values ) <> 1 OR group-values[ 1 ]-path IS NOT INITIAL
        OR ( group-values[ 1 ]-kind <> kind-text AND group-values[ 1 ]-kind <> kind-reference
             AND group-values[ 1 ]-kind <> kind-number ).
      fail( message = |Write: { group-name }: { hint }| line = group-line ).
    ENDIF.
    result = group-values[ 1 ]-text.
  ENDMETHOD.

ENDCLASS.
