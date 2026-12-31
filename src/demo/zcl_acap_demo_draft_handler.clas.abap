CLASS zcl_acap_demo_draft_handler DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! What happens while a project is a draft. These handlers are registered for Projects.drafts and Tasks.drafts;
    "! data and old are rows of the table entity, as for active entities. Nothing is refused here: the handlers of
    "! Projects and Tasks do that when the draft becomes active
    INTERFACES zif_acap_handler.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_highest,
        project TYPE zr_acapdemoproject-projectId,
        number  TYPE i,
      END OF ty_highest.
    "! The highest task number of the projects of this request
    DATA highest TYPE HASHED TABLE OF ty_highest WITH UNIQUE KEY project.
    "! The days between the dates, so that the user sees them before saving
    METHODS duration
      CHANGING row TYPE zr_acapdemoproject.
    "! The number of a new task: the one after the highest of the project, active or draft
    METHODS number
      CHANGING row TYPE zr_acapdemotask.
    "! The virtual property openTasks, counted in the draft
    METHODS open_tasks
      IMPORTING context TYPE REF TO zcl_acap_context.
ENDCLASS.



CLASS zcl_acap_demo_draft_handler IMPLEMENTATION.

  METHOD zif_acap_handler~handle.
    FIELD-SYMBOLS <project> TYPE zr_acapdemoproject.
    FIELD-SYMBOLS <task> TYPE zr_acapdemotask.
    IF context->event = zif_acap_handler=>event-read.
      open_tasks( context ).
    ELSEIF context->entity-name CP `Tasks*`.
      ASSIGN context->data->* TO <task>.
      number( CHANGING row = <task> ).
    ELSE.
      ASSIGN context->data->* TO <project>.
      duration( CHANGING row = <project> ).
    ENDIF.
  ENDMETHOD.


  METHOD duration.
    row-durationDays = COND #( WHEN row-startDate IS NOT INITIAL AND row-endDate >= row-startDate
                               THEN row-endDate - row-startDate ).
  ENDMETHOD.


  METHOD number.
    IF row-taskNo IS NOT INITIAL.
      RETURN.
    ENDIF.
    " a request may bring hundreds of tasks: the database is asked once for each project
    ASSIGN highest[ project = row-projectId ] TO FIELD-SYMBOL(<highest>).
    IF sy-subrc <> 0.
      SELECT MAX( taskNo ) FROM zr_acapdemotask WHERE projectId = @row-projectId INTO @DATA(active).
      SELECT MAX( taskno ) FROM zacap_dmo_task_d WHERE projectid = @row-projectId INTO @DATA(draft).
      INSERT VALUE #( project = row-projectId number = nmax( val1 = CONV i( active ) val2 = CONV i( draft ) ) )
             INTO TABLE highest ASSIGNING <highest>.
    ENDIF.
    <highest>-number = <highest>-number + 1.
    row-taskNo = <highest>-number.
  ENDMETHOD.


  METHOD open_tasks.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    DATA projects TYPE RANGE OF zacap_dmo_task_d-projectid.
    ASSIGN context->rows->* TO <rows>.
    LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<row>).
      ASSIGN COMPONENT `PROJECTID` OF STRUCTURE <row> TO FIELD-SYMBOL(<id>).
      APPEND VALUE #( sign = 'I' option = 'EQ' low = <id> ) TO projects.
    ENDLOOP.
    IF projects IS INITIAL.
      RETURN.
    ENDIF.
    " one SELECT for all rows
    SELECT projectid, COUNT( * ) AS open FROM zacap_dmo_task_d WHERE projectid IN @projects AND done <> 'X'
      GROUP BY projectid INTO TABLE @DATA(counts).
    LOOP AT projects INTO DATA(project).
      " the table expression changes sy-tabix: keep the row number first
      DATA(index) = sy-tabix.
      context->set_virtual( row = index name = `openTasks` value = VALUE #( counts[ projectid = project-low ]-open OPTIONAL ) ).
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
