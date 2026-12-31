"! The expressions of a projection as CAP writes them, calculated fields and the condition behind where, turned into
"! the syntax of $compute and $filter, which ZCL_ACAP_FILTER turns into SQL. A field of another entity
"! (Project.status) becomes a word of its own, zp1, zp2, ...; PATHS says which one it stands for
CLASS zcl_acap_cql DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE .

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_result,
        text  TYPE string,
        "! Project/status for zp1, and so on
        paths TYPE string_table,
        "! Of an assertion: what the words zx1, zx2, ... stand for, and the fields without a path, in small letters
        existences TYPE zif_acap_model=>ty_existences,
        fields     TYPE string_table,
      END OF ty_result.

    "! What a literal text stands for that the user name replaces when the statement is written
    CONSTANTS user_literal TYPE string VALUE `$user`.

    "! A value: price * 2, first || ' ' || last, case when done = true then 1 else 0 end
    CLASS-METHODS value
      IMPORTING tokens        TYPE zcl_acap_annotation=>ty_tokens
      RETURNING VALUE(result) TYPE ty_result
      RAISING   zcx_acap_declaration.

    "! A condition: status = 'O' and (effort > 5 or Project.name like 'A%')
    CLASS-METHODS condition
      IMPORTING tokens        TYPE zcl_acap_annotation=>ty_tokens
      RETURNING VALUE(result) TYPE ty_result
      RAISING   zcx_acap_declaration.

    "! The value of @assert: case when endDate < startDate then 'message' end. Its conditions may contain
    "! exists Tasks[effort > 100]
    CLASS-METHODS assertion
      IMPORTING tokens        TYPE zcl_acap_annotation=>ty_tokens
      RETURNING VALUE(result) TYPE ty_result
      RAISING   zcx_acap_declaration.

  PRIVATE SECTION.
    DATA tokens TYPE zcl_acap_annotation=>ty_tokens.
    DATA position TYPE i VALUE 1.
    DATA paths TYPE string_table.
    DATA fields TYPE string_table.
    "! exists is possible here
    DATA asserting TYPE abap_bool.
    DATA existences TYPE zif_acap_model=>ty_existences.

    "! exists Tasks[...] behind the word exists: the word that stands for it
    METHODS existence RETURNING VALUE(result) TYPE string RAISING zcx_acap_declaration.

    METHODS constructor
      IMPORTING tokens TYPE zcl_acap_annotation=>ty_tokens.
    METHODS fail
      IMPORTING message TYPE string
      RAISING   zcx_acap_declaration.
    "! The word at the current position (ahead: behind it) as written; empty at the end
    METHODS peek
      IMPORTING ahead         TYPE i DEFAULT 0
      RETURNING VALUE(result) TYPE string.
    "! True when that word is the given one, in any case
    METHODS is
      IMPORTING word          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    "! Takes the word if it is the given one
    METHODS take
      IMPORTING word          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS expect
      IMPORTING word TYPE string
      RAISING   zcx_acap_declaration.
    METHODS at_end
      RAISING zcx_acap_declaration.
    METHODS or_part RETURNING VALUE(result) TYPE string RAISING zcx_acap_declaration.
    METHODS and_part RETURNING VALUE(result) TYPE string RAISING zcx_acap_declaration.
    METHODS predicate RETURNING VALUE(result) TYPE string RAISING zcx_acap_declaration.
    "! True when the parenthesis here holds a condition, not a value
    METHODS holds_condition RETURNING VALUE(result) TYPE abap_bool.
    METHODS sum RETURNING VALUE(result) TYPE string RAISING zcx_acap_declaration.
    METHODS product RETURNING VALUE(result) TYPE string RAISING zcx_acap_declaration.
    METHODS factor RETURNING VALUE(result) TYPE string RAISING zcx_acap_declaration.
    METHODS case_value RETURNING VALUE(result) TYPE string RAISING zcx_acap_declaration.
    METHODS function
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.
    "! subject like 'a%': only patterns that OData has a function for
    METHODS like
      IMPORTING subject       TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.
ENDCLASS.



CLASS zcl_acap_cql IMPLEMENTATION.

  METHOD value.
    DATA(reader) = NEW zcl_acap_cql( tokens ).
    result-text = reader->sum( ).
    reader->at_end( ).
    result-paths = reader->paths.
  ENDMETHOD.


  METHOD condition.
    DATA(reader) = NEW zcl_acap_cql( tokens ).
    result-text = reader->or_part( ).
    reader->at_end( ).
    result-paths = reader->paths.
  ENDMETHOD.


  METHOD assertion.
    DATA(reader) = NEW zcl_acap_cql( tokens ).
    reader->asserting = abap_true.
    IF reader->is( `case` ) = abap_false.
      reader->fail( `Write: @assert: (case when <condition> then '<message>' end)` ).
    ENDIF.
    result-text = reader->case_value( ).
    reader->at_end( ).
    result-paths = reader->paths.
    result-existences = reader->existences.
    result-fields = reader->fields.
  ENDMETHOD.


  METHOD existence.
    DATA(path) = peek( ).
    IF NOT matches( val = path pcre = `[A-Za-z_]\w*(\.[A-Za-z_]\w*)*` ).
      fail( `Write: exists <Association>[<condition>]` ).
    ENDIF.
    position = position + 1.
    DATA(inner) = NEW zcl_acap_cql( VALUE #( ) ).
    inner->asserting = abap_true.
    inner->existences = existences.
    DATA(text) = ``.
    IF take( `[` ) = abap_true.
      DATA(depth) = 1.
      WHILE position <= lines( tokens ).
        DATA(token) = tokens[ position ].
        position = position + 1.
        depth = depth + SWITCH i( token-text WHEN `[` THEN 1 WHEN `]` THEN -1 ).
        IF depth = 0.
          EXIT.
        ENDIF.
        APPEND token TO inner->tokens.
      ENDWHILE.
      text = inner->or_part( ).
      inner->at_end( ).
    ELSEIF take( `[]` ) = abap_true.
      fail( |exists { path }[]: write a condition between the brackets, or leave them out| ).
    ENDIF.
    existences = inner->existences.
    DATA(uses) = inner->paths.
    " exists Tasks.Files[...]: there is a task for which exists Files[...]
    SPLIT path AT `.` INTO TABLE DATA(steps).
    DO lines( steps ) TIMES.
      result = |zx{ lines( existences ) + 1 }|.
      APPEND VALUE #( name = result path = steps[ lines( steps ) + 1 - sy-index ] text = text uses = uses ) TO existences.
      text = result.
      CLEAR uses.
    ENDDO.
  ENDMETHOD.


  METHOD constructor.
    me->tokens = tokens.
  ENDMETHOD.


  METHOD fail.
    DATA(line) = 0.
    IF tokens IS NOT INITIAL.
      line = tokens[ nmin( val1 = position val2 = lines( tokens ) ) ]-line.
    ENDIF.
    RAISE EXCEPTION NEW zcx_acap_declaration( message = message line = line ).
  ENDMETHOD.


  METHOD peek.
    result = VALUE #( tokens[ position + ahead ]-text OPTIONAL ).
  ENDMETHOD.


  METHOD is.
    result = xsdbool( to_lower( peek( ) ) = word ).
  ENDMETHOD.


  METHOD take.
    result = is( word ).
    IF result = abap_true.
      position = position + 1.
    ENDIF.
  ENDMETHOD.


  METHOD expect.
    IF take( word ) = abap_false.
      fail( |Expected '{ word }' in the expression, not '{ COND string( WHEN peek( ) IS INITIAL THEN `the end` ELSE peek( ) ) }'| ).
    ENDIF.
  ENDMETHOD.


  METHOD at_end.
    IF position <= lines( tokens ).
      fail( |Unexpected '{ peek( ) }' in the expression| ).
    ENDIF.
  ENDMETHOD.


  METHOD or_part.
    result = and_part( ).
    WHILE take( `or` ) = abap_true.
      result = |( { result } or { and_part( ) } )|.
    ENDWHILE.
  ENDMETHOD.


  METHOD and_part.
    result = predicate( ).
    WHILE take( `and` ) = abap_true.
      result = |( { result } and { predicate( ) } )|.
    ENDWHILE.
  ENDMETHOD.


  METHOD holds_condition.
    " a comparison or a logical word directly inside it says so
    DATA(depth) = 0.
    LOOP AT tokens INTO DATA(token) FROM position.
      DATA(word) = to_lower( token-text ).
      IF word = `(`.
        depth = depth + 1.
      ELSEIF word = `)`.
        depth = depth - 1.
        IF depth = 0.
          RETURN.
        ENDIF.
      ELSEIF word = `case`.
        depth = depth + 1000.
      ELSEIF word = `end`.
        depth = depth - 1000.
      ELSEIF depth < 1000 AND matches( val = word pcre = `=|<|>|<=|>=|<>|!=|and|or|not|like|in|is|between|exists` ).
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD predicate.
    IF take( `not` ) = abap_true.
      result = |not ( { predicate( ) } )|.
      RETURN.
    ENDIF.
    IF asserting = abap_true AND take( `exists` ) = abap_true.
      result = existence( ).
      RETURN.
    ENDIF.
    IF is( `exists` ) = abap_true.
      fail( `exists is not possible in a projection; only fields of the entity and of entities it leads to by associations to one` ).
    ENDIF.
    IF is( `(` ) = abap_true AND holds_condition( ) = abap_true.
      expect( `(` ).
      result = |( { or_part( ) } )|.
      expect( `)` ).
      RETURN.
    ENDIF.

    DATA(left) = sum( ).
    DATA(operator) = SWITCH string( peek( )
      WHEN `=` THEN `eq` WHEN `<>` OR `!=` THEN `ne` WHEN `<` THEN `lt` WHEN `<=` THEN `le` WHEN `>` THEN `gt` WHEN `>=` THEN `ge` ).
    IF operator IS NOT INITIAL.
      position = position + 1.
      result = |{ left } { operator } { sum( ) }|.
      RETURN.
    ENDIF.
    IF take( `is` ) = abap_true.
      operator = COND #( WHEN take( `not` ) = abap_true THEN `ne` ELSE `eq` ).
      expect( `null` ).
      result = |{ left } { operator } null|.
      RETURN.
    ENDIF.
    DATA(negated) = take( `not` ).
    IF take( `between` ) = abap_true.
      DATA(low) = sum( ).
      expect( `and` ).
      result = |( { left } ge { low } and { left } le { sum( ) } )|.
    ELSEIF take( `like` ) = abap_true.
      result = like( left ).
    ELSEIF take( `in` ) = abap_true.
      expect( `(` ).
      DATA(items) = VALUE string_table( ( sum( ) ) ).
      WHILE take( `,` ) = abap_true.
        APPEND sum( ) TO items.
      ENDWHILE.
      expect( `)` ).
      result = |{ left } in ({ concat_lines_of( table = items sep = `,` ) })|.
    ELSEIF negated = abap_true.
      fail( `Expected between, like or in behind not` ).
    ELSE.
      " a Boolean field alone
      result = left.
    ENDIF.
    IF negated = abap_true.
      result = |not ( { result } )|.
    ENDIF.
  ENDMETHOD.


  METHOD like.
    DATA(pattern) = peek( ).
    IF NOT matches( val = pattern pcre = `'.*'` ).
      fail( `Write the pattern of like in quotes` ).
    ENDIF.
    position = position + 1.
    DATA(inner) = substring( val = pattern off = 1 len = strlen( pattern ) - 2 ).
    DATA(starts_open) = xsdbool( matches( val = inner pcre = `%.*` ) ).
    DATA(ends_open) = xsdbool( matches( val = inner pcre = `.+%` ) ).
    IF starts_open = abap_true.
      inner = substring( val = inner off = 1 ).
    ENDIF.
    IF ends_open = abap_true.
      inner = substring( val = inner len = strlen( inner ) - 1 ).
    ENDIF.
    IF inner CA `%_`.
      fail( |like { pattern }: only a % at the beginning or the end is possible| ).
    ENDIF.
    result = COND #( WHEN starts_open = abap_true AND ends_open = abap_true THEN |contains({ subject },'{ inner }')|
                     WHEN starts_open = abap_true THEN |endswith({ subject },'{ inner }')|
                     WHEN ends_open = abap_true THEN |startswith({ subject },'{ inner }')|
                     ELSE |{ subject } eq '{ inner }'| ).
  ENDMETHOD.


  METHOD sum.
    result = product( ).
    DO.
      IF take( `+` ) = abap_true.
        result = |( { result } add { product( ) } )|.
      ELSEIF take( `-` ) = abap_true.
        result = |( { result } sub { product( ) } )|.
      ELSEIF matches( val = peek( ) pcre = `-[\w$].*` ).
        " a-1 is read as a and -1
        tokens[ position ]-text = substring( val = peek( ) off = 1 ).
        result = |( { result } sub { product( ) } )|.
      ELSEIF is( `|` ) = abap_true AND peek( 1 ) = `|`.
        position = position + 2.
        result = |concat({ result },{ product( ) })|.
      ELSE.
        EXIT.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD product.
    result = factor( ).
    DO.
      IF take( `*` ) = abap_true.
        result = |( { result } mul { factor( ) } )|.
      ELSEIF take( `/` ) = abap_true.
        result = |( { result } divby { factor( ) } )|.
      ELSE.
        EXIT.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD factor.
    DATA(token) = peek( ).
    DATA(word) = to_lower( token ).
    IF token IS INITIAL.
      fail( `The expression ends too early` ).
    ENDIF.
    IF word = `case`.
      result = case_value( ).
      RETURN.
    ENDIF.
    position = position + 1.
    IF word = `(`.
      result = |( { sum( ) } )|.
      expect( `)` ).
    ELSEIF word = `-`.
      result = |( 0 sub { factor( ) } )|.
    ELSEIF substring( val = token len = 1 ) = `'`.
      " a date or time stamp is written in quotes, as in CAP
      result = COND #( WHEN matches( val = token pcre = `'\d{4}-\d{2}-\d{2}(T\d{2}:\d{2}(:\d{2}(\.\d+)?)?Z)?'` )
                       THEN substring( val = token off = 1 len = strlen( token ) - 2 )
                       ELSE token ).
    ELSEIF ( word = `date` OR word = `time` OR word = `timestamp` ) AND matches( val = peek( ) pcre = `'.*'` ).
      result = substring( val = peek( ) off = 1 len = strlen( peek( ) ) - 2 ).
      position = position + 1.
    ELSEIF matches( val = word pcre = `-?\d+(\.\d+)?` ) OR word = `true` OR word = `false` OR word = `null`.
      result = word.
    ELSEIF word = `$now`.
      result = `now()`.
    ELSEIF word = `$user` OR word = `$user.id`.
      result = |'{ user_literal }'|.
    ELSEIF matches( val = word pcre = `-[a-z_].*` ).
      position = position - 1.
      tokens[ position ]-text = substring( val = token off = 1 ).
      result = |( 0 sub { factor( ) } )|.
    ELSEIF matches( val = word pcre = `[a-z_]\w*` ) AND is( `(` ) = abap_true.
      result = function( word ).
    ELSEIF matches( val = word pcre = `[a-z_]\w*` ).
      result = word.
      IF NOT line_exists( fields[ table_line = word ] ).
        APPEND word TO fields.
      ENDIF.
    ELSEIF matches( val = word pcre = `[a-z_]\w*(\.[a-z_]\w*)+` ).
      DATA(path) = replace( val = token sub = `.` with = `/` occ = 0 ).
      READ TABLE paths TRANSPORTING NO FIELDS WITH KEY table_line = path.
      DATA(number) = sy-tabix.
      IF sy-subrc <> 0.
        APPEND path TO paths.
        number = lines( paths ).
      ENDIF.
      result = |zp{ number }|.
    ELSE.
      position = position - 1.
      fail( |'{ token }' is no field, value or function| ).
    ENDIF.
  ENDMETHOD.


  METHOD case_value.
    expect( `case` ).
    DATA(subject) = COND string( WHEN is( `when` ) = abap_false THEN sum( ) ).
    DATA branches TYPE string_table.
    WHILE take( `when` ) = abap_true.
      DATA(condition) = COND string( WHEN subject IS INITIAL THEN or_part( ) ELSE |{ subject } eq { sum( ) }| ).
      expect( `then` ).
      APPEND |{ condition } : { sum( ) }| TO branches.
    ENDWHILE.
    IF branches IS INITIAL.
      fail( `case needs when <condition> then <value>` ).
    ENDIF.
    IF take( `else` ) = abap_true.
      APPEND |true : { sum( ) }| TO branches.
    ENDIF.
    expect( `end` ).
    result = |case({ concat_lines_of( table = branches sep = `,` ) })|.
  ENDMETHOD.


  METHOD function.
    DATA args TYPE string_table.
    expect( `(` ).
    IF name = `cast`.
      APPEND sum( ) TO args.
      expect( `as` ).
      DATA(type) = SWITCH string( to_lower( peek( ) )
        WHEN `string` THEN `Edm.String` WHEN `integer` THEN `Edm.Int32` WHEN `int64` THEN `Edm.Int64`
        WHEN `decimal` THEN `Edm.Decimal` WHEN `double` THEN `Edm.Double` WHEN `date` THEN `Edm.Date` WHEN `time` THEN `Edm.TimeOfDay` ).
      IF type IS INITIAL.
        fail( |cast: '{ peek( ) }' is no type; use String, Integer, Int64, Decimal, Double, Date or Time| ).
      ENDIF.
      position = position + 1.
      expect( `)` ).
      result = |cast({ args[ 1 ] },{ type })|.
      RETURN.
    ENDIF.
    IF name = `count` OR name = `sum` OR name = `min` OR name = `max` OR name = `avg`.
      fail( |{ name } is not possible in a projection; ask for it with $apply| ).
    ENDIF.
    IF is( `)` ) = abap_false.
      APPEND sum( ) TO args.
      WHILE take( `,` ) = abap_true.
        APPEND sum( ) TO args.
      ENDWHILE.
    ENDIF.
    expect( `)` ).
    DATA(known) = SWITCH string( name WHEN `lower` THEN `tolower` WHEN `upper` THEN `toupper` WHEN `ceil` THEN `ceiling`
                                      WHEN `substr` THEN `substring` ELSE name ).
    result = |{ known }({ concat_lines_of( table = args sep = `,` ) })|.
  ENDMETHOD.

ENDCLASS.
