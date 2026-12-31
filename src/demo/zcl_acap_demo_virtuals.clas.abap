CLASS zcl_acap_demo_virtuals DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! After read, entity Projects: fills the virtual property openTasks (tasks that are not done) of all rows of
    "! the read with one SELECT, however many projects the page has
    INTERFACES zif_acap_handler.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_acap_demo_virtuals IMPLEMENTATION.

  METHOD zif_acap_handler~handle.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    ASSIGN context->rows->* TO <rows>.
    DATA ids TYPE RANGE OF zr_acapdemotask-projectId.
    LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<row>).
      ASSIGN COMPONENT `PROJECTID` OF STRUCTURE <row> TO FIELD-SYMBOL(<id>).
      APPEND VALUE #( sign = 'I' option = 'EQ' low = <id> ) TO ids.
    ENDLOOP.
    IF ids IS INITIAL.
      RETURN.
    ENDIF.
    SELECT projectId, COUNT( * ) AS open_count
      FROM zr_acapdemotask
      WHERE projectId IN @ids AND done <> 'X'
      GROUP BY projectId
      INTO TABLE @DATA(counts).
    LOOP AT <rows> ASSIGNING <row>.
      " READ TABLE changes sy-tabix: keep the row number first
      DATA(row_number) = sy-tabix.
      ASSIGN COMPONENT `PROJECTID` OF STRUCTURE <row> TO <id>.
      DATA(open) = VALUE i( ).
      READ TABLE counts INTO DATA(found) WITH KEY projectId = <id>.
      IF sy-subrc = 0.
        open = found-open_count.
      ENDIF.
      context->set_virtual( row = row_number name = `openTasks` value = open ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
