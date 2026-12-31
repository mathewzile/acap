CLASS zcl_acap_log DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    " The levels of ZR_ACAPLogConfig: off (the default, nothing is written), errors (status 500 and above),
    " refusals (status 400 and above), all
    CONSTANTS:
      BEGIN OF level,
        off      TYPE i VALUE 0,
        errors   TYPE i VALUE 1,
        refusals TYPE i VALUE 2,
        all      TYPE i VALUE 3,
      END OF level.

    "! 0 to 3 for OFF, ERRORS, REFUSALS, ALL; an unknown word is OFF
    CLASS-METHODS level_of
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE i.

    "! Whether a request that ended with this status is written at the configured level
    CLASS-METHODS is_wanted
      IMPORTING configured    TYPE i
                status        TYPE i
      RETURNING VALUE(result) TYPE abap_bool.

    "! The highest level the switches of the user and of the endpoint (the mount path) give, as far as they
    "! have not expired. One SELECT.
    METHODS configured
      IMPORTING user          TYPE string
                endpoint      TYPE string
      RETURNING VALUE(result) TYPE i.

    "! Writes one request to the application log object ZACAP. The log is saved on the service connection of the
    "! application log: it is neither committed nor lost with the work of the request. It never raises:
    "! a log that cannot be written must not break a request.
    METHODS write
      IMPORTING method TYPE string
                path   TYPE string
                status TYPE i
                millis TYPE i
                user   TYPE string
                text   TYPE string OPTIONAL.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_acap_log IMPLEMENTATION.

  METHOD level_of.
    result = SWITCH #( to_upper( condense( text ) )
                       WHEN `ERRORS`   THEN level-errors
                       WHEN `REFUSALS` THEN level-refusals
                       WHEN `ALL`      THEN level-all
                       ELSE level-off ).
  ENDMETHOD.


  METHOD is_wanted.
    result = SWITCH #( configured
                       WHEN level-errors   THEN xsdbool( status >= 500 )
                       WHEN level-refusals THEN xsdbool( status >= 400 )
                       WHEN level-all      THEN abap_true
                       ELSE abap_false ).
  ENDMETHOD.


  METHOD configured.
    DATA(user_name) = CONV zr_acaplogconfig-value( user ).
    DATA(path) = CONV zr_acaplogconfig-value( endpoint ).
    SELECT logLevel, expiresAt FROM zr_acaplogconfig
      WHERE ( scope = 'USER' AND value = @user_name ) OR ( scope = 'ENDPOINT' AND value = @path )
      INTO TABLE @DATA(rows).
    DATA(now) = utclong_current( ).
    LOOP AT rows INTO DATA(row).
      IF row-expiresAt IS NOT INITIAL AND row-expiresAt < now.
        CONTINUE.
      ENDIF.
      result = nmax( val1 = result val2 = level_of( CONV string( row-logLevel ) ) ).
    ENDLOOP.
  ENDMETHOD.


  METHOD write.
    TRY.
        DATA(external_id) = |{ method } { path }|.
        IF strlen( external_id ) > 100.
          external_id = substring( val = external_id len = 100 ).
        ENDIF.
        DATA(log) = cl_bali_log=>create_with_header(
                      header = cl_bali_header_setter=>create( object      = 'ZACAP'
                                                              subobject   = 'REQUEST'
                                                              external_id = CONV #( external_id ) ) ).
        DATA(line) = |{ method } { path } -> { status } in { millis } ms, user { user }{ COND string( WHEN text IS NOT INITIAL THEN `: ` && text ) }|.
        IF strlen( line ) > 200.
          line = substring( val = line len = 200 ).
        ENDIF.
        log->add_item( item = cl_bali_free_text_setter=>create(
                                severity = COND #( WHEN status >= 500 THEN if_bali_constants=>c_severity_error
                                                   WHEN status >= 400 THEN if_bali_constants=>c_severity_warning
                                                   ELSE if_bali_constants=>c_severity_status )
                                text     = CONV #( line ) ) ).
        cl_bali_log_db=>get_instance( )->save_log_2nd_db_connection( log = log ).
      CATCH cx_bali_runtime cx_root.
        " no log is better than a broken request
        RETURN.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
