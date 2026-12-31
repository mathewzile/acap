"! JSON fragments that are added to a row: virtual properties and $compute values
CLASS zcl_acap_fragments DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING access   TYPE REF TO zcl_acap_access
                handlers TYPE zif_acap_handler=>ty_registrations
                request  TYPE REF TO zif_axp_request.

    "! Puts a fragment such as ,"Items":[] before the closing brace of a JSON object
    CLASS-METHODS inject
      IMPORTING json          TYPE string
                fragment      TYPE string
      RETURNING VALUE(result) TYPE string.

    "! One JSON fragment per row with the virtual properties of the entity: ,"openTasks":3. Runs the after read
    "! handlers once for all rows. names: the selected properties, empty for all. Empty fragments if none is virtual.
    METHODS virtual_fragments
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                names         TYPE string_table
                rows          TYPE STANDARD TABLE
                ieee754       TYPE abap_bool
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_axp_http_error.

    "! One JSON fragment per row with the $compute properties that are shown: ,"total":12
    CLASS-METHODS computed_fragments
      IMPORTING computed      TYPE zif_acap_url=>ty_computeds
                rows          TYPE STANDARD TABLE
                ieee754       TYPE abap_bool
      RETURNING VALUE(result) TYPE string_table
      RAISING   zcx_axp_http_error.

  PRIVATE SECTION.
    DATA access TYPE REF TO zcl_acap_access.
    DATA handlers TYPE zif_acap_handler=>ty_registrations.
    DATA request TYPE REF TO zif_axp_request.
    "! Runs the after read handlers of the entity. flag: only for the rows with this IsActiveEntity
    METHODS ask
      IMPORTING entity TYPE zif_acap_model=>ty_entity
                rows   TYPE STANDARD TABLE
                flag   TYPE abap_bool OPTIONAL
      CHANGING  values TYPE zcl_acap_context=>ty_virtuals
      RAISING   zcx_axp_http_error.
ENDCLASS.



CLASS zcl_acap_fragments IMPLEMENTATION.

  METHOD constructor.
    me->access = access.
    me->handlers = handlers.
    me->request = request.
  ENDMETHOD.


  METHOD inject.
    " an object without a member takes the fragment without its leading comma
    IF json = `{}` AND substring( val = fragment len = 1 ) = `,`.
      result = `{` && substring( val = fragment off = 1 ) && `}`.
      RETURN.
    ENDIF.
    result = substring( val = json len = strlen( json ) - 1 ) && fragment && `}`.
  ENDMETHOD.


  METHOD ask.
    IF NOT line_exists( handlers[ phase = zif_acap_handler=>phase-after entity = entity-name event = zif_acap_handler=>event-read ] ).
      RETURN.
    ENDIF.
    FIELD-SYMBOLS <asked> TYPE STANDARD TABLE.
    DATA asked TYPE REF TO data.
    CREATE DATA asked LIKE rows.
    ASSIGN asked->* TO <asked>.
    " where each of the rows is in the page
    DATA places TYPE STANDARD TABLE OF i WITH EMPTY KEY.
    IF flag IS NOT SUPPLIED.
      <asked> = rows.
    ELSE.
      LOOP AT rows ASSIGNING FIELD-SYMBOL(<row>).
        DATA(place) = sy-tabix.
        ASSIGN COMPONENT zcl_acap_draft_model=>flag OF STRUCTURE <row> TO FIELD-SYMBOL(<flag>).
        IF <flag> = flag.
          APPEND <row> TO <asked>.
          APPEND place TO places.
        ENDIF.
      ENDLOOP.
      IF places IS INITIAL.
        RETURN.
      ENDIF.
    ENDIF.
    LOOP AT handlers INTO DATA(registration)
         WHERE phase = zif_acap_handler=>phase-after AND entity = entity-name AND event = zif_acap_handler=>event-read.
      DATA(context) = NEW zcl_acap_context( event = zif_acap_handler=>event-read entity = entity request = request
                                            rows = asked ).
      registration-handler->handle( context ).
      " a later handler overrides an earlier one
      LOOP AT context->virtuals INTO DATA(set).
        IF places IS NOT INITIAL.
          set-row = VALUE #( places[ set-row ] OPTIONAL ).
        ENDIF.
        ASSIGN values[ row = set-row name = set-name ] TO FIELD-SYMBOL(<set>).
        IF sy-subrc = 0.
          <set>-value = set-value.
        ELSE.
          INSERT set INTO TABLE values.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD virtual_fragments.
    FIELD-SYMBOLS <fragment> TYPE string.
    DO lines( rows ) TIMES.
      APPEND `` TO result.
    ENDDO.
    " a stream is not in the row; where it is and what it is
    LOOP AT entity-streams INTO DATA(stream).
      LOOP AT rows ASSIGNING FIELD-SYMBOL(<owner>).
        DATA(line) = sy-tabix.
        ASSIGN COMPONENT stream-media_type OF STRUCTURE <owner> TO FIELD-SYMBOL(<media_type>).
        IF sy-subrc <> 0 OR <media_type> IS INITIAL
            OR ( names IS NOT INITIAL AND NOT line_exists( names[ table_line = stream-media_type ] ) ).
          CONTINUE.
        ENDIF.
        DATA(keys) = VALUE zif_acap_url=>ty_keys( ).
        LOOP AT entity-keys INTO DATA(key_name).
          DATA(key_field) = entity-fields[ name = key_name ].
          ASSIGN COMPONENT key_name OF STRUCTURE <owner> TO FIELD-SYMBOL(<key>).
          APPEND VALUE #( field = key_name is_string = xsdbool( key_field-edm = `Edm.String` )
                          literal = zcl_acap_json=>format( field = key_field raw = <key> ieee754 = abap_false )-text ) TO keys.
        ENDLOOP.
        DATA(link) = |{ entity-name }{ zcl_acap_query=>key_text( entity = entity keys = keys ) }/{ stream-prop }|.
        result[ line ] = result[ line ]
          && |,"{ stream-prop }@odata.mediaContentType":"{ escape( val = |{ <media_type> }| format = cl_abap_format=>e_json_string ) }"|
          && |,"{ stream-prop }@odata.mediaReadLink":"{ escape( val = link format = cl_abap_format=>e_json_string ) }"|.
      ENDLOOP.
    ENDLOOP.
    DATA(virtual_fields) = VALUE zif_acap_model=>ty_fields( FOR f IN entity-fields WHERE ( virtual = abap_true )
                                                            ( f ) ).
    IF virtual_fields IS INITIAL OR rows IS INITIAL.
      RETURN.
    ENDIF.
    DATA values TYPE zcl_acap_context=>ty_virtuals.
    IF entity-draft-root IS INITIAL.
      ask( EXPORTING entity = entity rows = rows CHANGING values = values ).
    ELSE.
      " the drafts of a page go to the handlers of <Entity>.drafts, the active entities to those of the entity
      DATA(of_drafts) = entity.
      of_drafts-name = entity-name && zcl_acap_draft_model=>suffix.
      ask( EXPORTING entity = entity rows = rows flag = 'X' CHANGING values = values ).
      ask( EXPORTING entity = of_drafts rows = rows flag = ' ' CHANGING values = values ).
    ENDIF.
    LOOP AT virtual_fields INTO DATA(field).
      IF names IS NOT INITIAL AND NOT line_exists( names[ table_line = field-name ] ).
        CONTINUE.
      ENDIF.
      IF field-of_draft = abap_true.
        DATA(lists) = zcl_acap_draft=>messages_of( rows ).
        LOOP AT result ASSIGNING <fragment>.
          <fragment> = <fragment> && |,"{ field-prop }":{ lists[ sy-tabix ] }|.
        ENDLOOP.
        CONTINUE.
      ENDIF.
      LOOP AT result ASSIGNING <fragment>.
        DATA(index) = sy-tabix.
        DATA(json) = `null`.
        READ TABLE values INTO DATA(entry) WITH TABLE KEY row = index name = field-name.
        IF sy-subrc = 0.
          json = zcl_acap_json=>literal( field = field raw = entry-value->* ieee754 = ieee754 ).
        ENDIF.
        <fragment> = <fragment> && |,"{ field-prop }":{ json }|.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD computed_fragments.
    DO lines( rows ) TIMES.
      APPEND `` TO result.
    ENDDO.
    LOOP AT computed INTO DATA(item) WHERE shown = abap_true.
      DATA(field) = VALUE zif_acap_model=>ty_field( edm = item-edm prop = item-name name = item-column ).
      LOOP AT rows ASSIGNING FIELD-SYMBOL(<row>).
        DATA(index) = sy-tabix.
        ASSIGN COMPONENT to_upper( item-column ) OF STRUCTURE <row> TO FIELD-SYMBOL(<value>).
        DATA(json) = zcl_acap_json=>literal( field = field raw = <value> ieee754 = ieee754 ).
        ASSIGN COMPONENT to_upper( zcl_acap_query=>null_flag( item-column ) ) OF STRUCTURE <row> TO FIELD-SYMBOL(<is_null>).
        IF sy-subrc = 0 AND <is_null> = abap_true.
          json = `null`.
        ENDIF.
        result[ index ] = result[ index ] && |,"{ item-name }":{ json }|.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
