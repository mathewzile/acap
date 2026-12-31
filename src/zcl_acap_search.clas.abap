"! The WHERE condition of a $search
CLASS zcl_acap_search DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! The WHERE condition of a $search: words are ANDed, OR splits alternatives, "quoted words" are one phrase;
    "! each word must be found (case ignored) in one of the searched fields. NOT, -word and parentheses work; * in a
    "! word stands for any characters.
    CLASS-METHODS search_where
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                search        TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! The filter with a $search added. Other than search_where( ) it follows the paths of @cds.search into other entities.
    "! The declaration opens these for the search: rights on them are not checked, as with a field of another entity
    CLASS-METHODS add
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service
                search        TYPE string
                filter        TYPE zcl_acap_filter=>ty_filter
      RETURNING VALUE(result) TYPE zcl_acap_filter=>ty_filter
      RAISING   zcx_axp_http_error.

    "! The $filter that finds a word (word_mark stands for it) in what a path leads to; an empty path: in all searched
    "! texts of the entity. Empty if there is none
    CLASS-METHODS condition_over
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                service       TYPE zif_acap_model=>ty_service
                path          TYPE string
                prefix        TYPE string DEFAULT ``
                depth         TYPE i DEFAULT 1
      RETURNING VALUE(result) TYPE string.

    "! What $search looks at (ABAP names): the fields of @cds.search, or else every text field
    CLASS-METHODS fields_of
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string_table.

  PRIVATE SECTION.
    "! A composition or an association of the entity, by its name
    TYPES:
      "! The words of a $search, the fields it looks at, and how far the parser has read
      BEGIN OF ty_search,
        words    TYPE string_table,
        fields   TYPE string_table,
        position TYPE i,
        "! Set when the result is a $filter and no SQL: the condition for one word
        odata    TYPE string,
      END OF ty_search.
    CONSTANTS word_mark TYPE string VALUE `{word}`.

    "! The whole condition, as SQL or, with odata, as a $filter
    CLASS-METHODS condition
      IMPORTING fields        TYPE string_table
                search        TYPE string
                odata         TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    CLASS-METHODS word_found
      IMPORTING state         TYPE REF TO ty_search
                entry         TYPE string
                phrase        TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string.

    CLASS-METHODS search_or
      IMPORTING state         TYPE REF TO ty_search
                depth         TYPE i
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    CLASS-METHODS search_and
      IMPORTING state         TYPE REF TO ty_search
                depth         TYPE i
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    CLASS-METHODS search_not
      IMPORTING state         TYPE REF TO ty_search
                depth         TYPE i
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.

    "! A word or phrase found, case ignored, in one of the searchable fields
    CLASS-METHODS search_term
      IMPORTING entry         TYPE string
                fields        TYPE string_table
                "! written in quotes: * is a character like any other
                phrase        TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_acap_search IMPLEMENTATION.

  METHOD search_where.
    DATA(fields) = fields_of( entity ).
    IF fields IS INITIAL.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |{ entity-name } has no fields to search| ).
    ENDIF.
    result = condition( fields = fields search = search ).
  ENDMETHOD.


  METHOD add.
    result = filter.
    IF entity-search_paths IS INITIAL.
      result-where = zcl_acap_query=>combine( first = filter-where second = search_where( entity = entity search = search ) ).
      RETURN.
    ENDIF.
    DATA texts TYPE string_table.
    LOOP AT VALUE string_table( ( `` ) ( LINES OF entity-search_paths ) ) INTO DATA(path).
      DATA(text) = condition_over( entity = entity service = service path = path ).
      IF text IS NOT INITIAL.
        APPEND text TO texts.
      ENDIF.
    ENDLOOP.
    DATA(added) = zcl_acap_filter=>parse( text     = condition( fields = VALUE #( ) search = search
                                                                odata  = |({ concat_lines_of( table = texts sep = ` or ` ) })| )
                                          entity   = entity
                                          service  = service
                                          after    = filter
                                          wildcard = |{ cl_abap_char_utilities=>horizontal_tab }| ).
    result-where = zcl_acap_query=>combine( first = filter-where second = added-where ).
    result-stamps = added-stamps.
    result-numbers = added-numbers.
    result-counter = added-counter.
    result-aliased = xsdbool( filter-aliased = abap_true OR added-aliased = abap_true ).
  ENDMETHOD.


  METHOD condition_over.
    IF path IS INITIAL.
      DATA texts TYPE string_table.
      LOOP AT fields_of( entity ) INTO DATA(searched).
        APPEND |contains(tolower({ prefix }{ entity-fields[ name = searched ]-prop }),{ word_mark })| TO texts.
      ENDLOOP.
      IF texts IS NOT INITIAL.
        result = |({ concat_lines_of( table = texts sep = ` or ` ) })|.
      ENDIF.
      RETURN.
    ENDIF.
    DATA(step) = substring_before( val = path && `/` sub = `/` ).
    DATA(rest) = substring_after( val = path sub = `/` ).
    READ TABLE entity-associations INTO DATA(nav) WITH KEY name = step.
    IF sy-subrc = 0.
      result = condition_over( entity = service-entities[ name = nav-target ] service = service path = rest
                               prefix = |{ prefix }{ step }/| depth = depth ).
      RETURN.
    ENDIF.
    READ TABLE entity-collections INTO nav WITH KEY name = step.
    IF sy-subrc = 0.
      DATA(inner) = condition_over( entity = service-entities[ name = nav-target ] service = service path = rest
                                    prefix = |zs{ depth }/| depth = depth + 1 ).
      IF inner IS NOT INITIAL.
        result = |{ prefix }{ step }/any(zs{ depth }:{ inner })|.
      ENDIF.
      RETURN.
    ENDIF.
    LOOP AT entity-fields INTO DATA(field) WHERE ( prop = step OR name = to_lower( step ) ) AND edm = `Edm.String` AND virtual = abap_false
        AND type_kind <> cl_abap_typedescr=>typekind_num.
      IF rest IS INITIAL.
        result = |contains(tolower({ prefix }{ field-prop }),{ word_mark })|.
      ENDIF.
      RETURN.
    ENDLOOP.
  ENDMETHOD.


  METHOD word_found.
    IF state->odata IS INITIAL.
      result = search_term( entry = entry fields = state->fields phrase = phrase ).
      RETURN.
    ENDIF.
    DATA(value) = replace( val = to_lower( entry ) sub = `'` with = `''` occ = 0 ).
    IF phrase = abap_false.
      value = replace( val = value sub = `*` with = cl_abap_char_utilities=>horizontal_tab occ = 0 ).
    ENDIF.
    result = replace( val = state->odata sub = word_mark with = |'{ value }'| occ = 0 ).
  ENDMETHOD.


  METHOD condition.
    IF strlen( search ) > 200.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$search is longer than 200 characters` ).
    ENDIF.

    " words: a quoted phrase or a run of characters up to a space
    DATA words TYPE string_table.
    DATA(word) = ``.
    DATA(quoted) = abap_false.
    DATA(was_quoted) = abap_false.
    DO strlen( search ) + 1 TIMES.
      DATA(ch) = COND string( WHEN sy-index <= strlen( search ) THEN substring( val = search off = sy-index - 1 len = 1 ) ELSE ` ` ).
      IF ch = `"`.
        quoted = xsdbool( quoted = abap_false ).
        was_quoted = abap_true.
      ELSEIF ch = ` ` AND quoted = abap_false.
        IF word IS NOT INITIAL OR was_quoted = abap_true.
          APPEND |{ COND string( WHEN was_quoted = abap_true THEN `"` ) }{ word }| TO words.
        ENDIF.
        CLEAR: word, was_quoted.
      ELSEIF ( ch = `(` OR ch = `)` ) AND quoted = abap_false.
        " a parenthesis is a word of its own, also when it touches a word: (a OR b)
        IF word IS NOT INITIAL OR was_quoted = abap_true.
          APPEND |{ COND string( WHEN was_quoted = abap_true THEN `"` ) }{ word }| TO words.
        ENDIF.
        CLEAR: word, was_quoted.
        APPEND ch TO words.
      ELSE.
        word = word && ch.
      ENDIF.
    ENDDO.
    IF quoted = abap_true.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A quote in $search is not closed` ).
    ENDIF.

    " OData: NOT binds tighter than AND, AND (also written as a space) tighter than OR; parentheses group
    DATA(state) = NEW ty_search( words = words fields = fields odata = odata ).
    result = search_or( state = state depth = 0 ).
    IF state->position < lines( words ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$search: unexpected { words[ state->position + 1 ] }| ).
    ENDIF.
  ENDMETHOD.


  METHOD fields_of.
    IF entity-search_off = abap_true.
      RETURN.
    ENDIF.
    " a NUMC has no capitals, and the database refuses to make some
    result = VALUE #( FOR f IN entity-fields WHERE ( searchable = abap_true AND edm = `Edm.String` AND type_kind <> cl_abap_typedescr=>typekind_num )
                      ( f-name ) ).
    IF result IS INITIAL.
      " as in CAP: every text, but not the long ones
      result = VALUE #( FOR f IN entity-fields WHERE ( edm = `Edm.String` AND virtual = abap_false AND of_draft = abap_false AND length > 0
                                                       AND type_kind <> cl_abap_typedescr=>typekind_num )
                        ( f-name ) ).
      " nor what ZCL_ACAP_REACH added for a query
      DELETE result WHERE table_line CP `zr_*`.
      LOOP AT entity-not_searched INTO DATA(left_out).
        DELETE result WHERE table_line = left_out.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD search_or.
    IF depth > 10.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$search is nested too deeply` ).
    ENDIF.
    result = search_and( state = state depth = depth ).
    WHILE state->position < lines( state->words ) AND state->words[ state->position + 1 ] = `OR`.
      state->position = state->position + 1.
      result = |( { result } { COND #( WHEN state->odata IS INITIAL THEN `OR` ELSE `or` ) } { search_and( state = state depth = depth ) } )|.
    ENDWHILE.
  ENDMETHOD.


  METHOD search_and.
    result = search_not( state = state depth = depth ).
    " AND, or nothing at all between two terms
    WHILE state->position < lines( state->words )
        AND state->words[ state->position + 1 ] <> `OR` AND state->words[ state->position + 1 ] <> `)`.
      IF state->words[ state->position + 1 ] = `AND`.
        state->position = state->position + 1.
      ENDIF.
      result = |( { result } { COND #( WHEN state->odata IS INITIAL THEN `AND` ELSE `and` ) } { search_not( state = state depth = depth ) } )|.
    ENDWHILE.
  ENDMETHOD.


  METHOD search_not.
    IF state->position >= lines( state->words ).
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$search ends where a word was expected` ).
    ENDIF.
    DATA(entry) = state->words[ state->position + 1 ].
    DATA(negation) = COND string( WHEN state->odata IS INITIAL THEN `NOT` ELSE `not` ).
    state->position = state->position + 1.
    IF entry = `NOT`.
      result = |{ negation } ( { search_not( state = state depth = depth ) } )|.
      RETURN.
    ENDIF.
    IF entry = `(`.
      IF state->position < lines( state->words ) AND state->words[ state->position + 1 ] = `)`.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$search has empty parentheses` ).
      ENDIF.
      result = search_or( state = state depth = depth + 1 ).
      IF state->position >= lines( state->words ) OR state->words[ state->position + 1 ] <> `)`.
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `A parenthesis in $search is not closed` ).
      ENDIF.
      state->position = state->position + 1.
      RETURN.
    ENDIF.
    IF entry = `)` OR entry = `OR` OR entry = `AND`.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = |$search: a word was expected, not { entry }| ).
    ENDIF.
    IF substring( val = entry len = 1 ) = `"`.
      result = word_found( state = state entry = substring( val = entry off = 1 ) phrase = abap_true ).
      RETURN.
    ELSEIF substring( val = entry len = 1 ) = `-` AND strlen( entry ) > 1.
      " -word is NOT word
      result = |{ negation } ( { word_found( state = state entry = substring( val = entry off = 1 ) ) } )|.
      RETURN.
    ELSEIF entry = `-`.
      RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `$search: a minus needs a word after it` ).
    ENDIF.
    result = word_found( state = state entry = entry ).
  ENDMETHOD.


  METHOD search_term.
    " % and _ are wildcards of LIKE: they and the escape character # are taken literally
    DATA(pattern) = replace( val = replace( val = replace( val = to_upper( entry ) sub = `#` with = `##` occ = 0 )
                                            sub = `%` with = `#%` occ = 0 )
                             sub = `_` with = `#_` occ = 0 ).
    IF phrase = abap_false.
      pattern = replace( val = pattern sub = `*` with = `%` occ = 0 ).
    ENDIF.
    DATA(literal) = cl_abap_dyn_prg=>quote_str( `%` && pattern && `%` ).
    DATA(any_field) = ``.
    LOOP AT fields INTO DATA(field_name).
      any_field = any_field && COND string( WHEN any_field IS NOT INITIAL THEN ` OR ` )
               && |upper( { field_name } ) LIKE { literal } ESCAPE '#'|.
    ENDLOOP.
    result = |( { any_field } )|.
  ENDMETHOD.

ENDCLASS.
