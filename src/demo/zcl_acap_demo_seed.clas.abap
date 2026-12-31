"! Puts the demo back to a known set of show data: deletes and refills projects with tasks, steps and details, tags,
"! memos and files. Statuses and their texts are only added where missing; categories and log switches are not touched. It commits.
"! ?volume=10000 adds that many further projects with three tasks each (at most 20000), for speed measurements;
"! &tasks=20 gives each of them that many tasks instead (1 to 20).
CLASS zcl_acap_demo_seed DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.

  PRIVATE SECTION.
    TYPES ty_projects TYPE STANDARD TABLE OF zr_acapdemoproject WITH EMPTY KEY.
    TYPES ty_tasks TYPE STANDARD TABLE OF zr_acapdemotask WITH EMPTY KEY.

    METHODS projects
      IMPORTING today         TYPE d
      RETURNING VALUE(result) TYPE ty_projects
      RAISING   zcx_axp_http_error.
    METHODS tasks
      IMPORTING today         TYPE d
      RETURNING VALUE(result) TYPE ty_tasks.
    METHODS volume
      IMPORTING count     TYPE i
                today     TYPE d
                per       TYPE i
      CHANGING  projects  TYPE ty_projects
                tasks     TYPE ty_tasks
      RAISING   zcx_axp_http_error.
    "! The interval 01 of the number range object ZACAP_DEMO, made once: intervals are data, not part of the object
    METHODS ticket_numbers
      RAISING zcx_axp_http_error.
    METHODS bytes
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE xstring.
ENDCLASS.



CLASS zcl_acap_demo_seed IMPLEMENTATION.

  METHOD zif_axp_handler~handle.
    DATA(today) = cl_abap_context_info=>get_system_date( ).
    DATA(project_rows) = projects( today ).
    DATA(task_rows) = tasks( today ).
    DATA(wanted) = req->query( `volume` ).
    IF wanted IS NOT INITIAL.
      IF NOT matches( val = wanted pcre = `\d{1,5}` ).
        RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `volume is a number from 0 to 20000` target = `volume` ).
      ENDIF.
      DATA(per) = 3.
      DATA(asked) = req->query( `tasks` ).
      IF asked IS NOT INITIAL.
        IF NOT matches( val = asked pcre = `[1-9]|1[0-9]|20` ).
          RAISE EXCEPTION zcx_axp_http_error=>bad_request( message = `tasks is a number from 1 to 20` target = `tasks` ).
        ENDIF.
        per = asked.
      ENDIF.
      volume( EXPORTING count = nmin( val1 = CONV i( wanted ) val2 = 20000 ) today = today per = per
              CHANGING  projects = project_rows tasks = task_rows ).
    ENDIF.

    DATA tags TYPE STANDARD TABLE OF zr_acapdemotag WITH EMPTY KEY.
    tags = VALUE #( ( tagId = '11111111111111111111111111111111' tagText = `Urgent` )
                    ( tagId = '22222222222222222222222222222222' tagText = `Customer facing` )
                    ( tagId = '33333333333333333333333333333333' tagText = `Internal` ) ).

    " a memo with the id of a project shows that project's tasks as its MemoTasks
    DATA memos TYPE STANDARD TABLE OF zr_acapdemomemo WITH EMPTY KEY.
    memos = VALUE #( ( memoId = `P1` pinned = abap_true
                       body = `Kick-off done. The new shop goes live before the summer campaign.` )
                     ( memoId = `P2` body = `Waiting for the review of the budget.` ) ).

    DATA files TYPE STANDARD TABLE OF zr_acapdemofile WITH EMPTY KEY.
    DATA(eol) = cl_abap_char_utilities=>cr_lf.
    files = VALUE #( changedAt = utclong_current( )
      ( fileId = `F1` fileName = `project plan.txt` mimeType = `text/plain`
        content = bytes( |Website relaunch{ eol }1. Design{ eol }2. Build{ eol }3. Go live{ eol }| ) )
      ( fileId = `F2` fileName = `budget.csv` mimeType = `text/csv`
        content = bytes( |project,budget{ eol }P1,45000{ eol }P2,250000{ eol }P3,12000{ eol }| ) ) ).

    " the texts of the statuses: what is there already stays as it is
    DATA texts TYPE STANDARD TABLE OF zr_acapdemostatustext WITH EMPTY KEY.
    texts = VALUE #( ( status = `N` locale = `en` text = `New` )
                     ( status = `N` locale = `de` text = `Neu` )
                     ( status = `R` locale = `en` text = `In review` )
                     ( status = `R` locale = `de` text = `In Prüfung` )
                     ( status = `A` locale = `en` text = `Approved` )
                     ( status = `A` locale = `de` text = `Genehmigt` ) ).

    DATA statuses TYPE STANDARD TABLE OF zr_acapdemostatus WITH EMPTY KEY.
    statuses = VALUE #( ( status = `N` text = `New` ) ( status = `R` text = `In review` ) ( status = `A` text = `Approved` ) ).

    " P3 and P5 have no details; of the volume projects every second one has them
    DATA details TYPE STANDARD TABLE OF zr_acapdemoprojectdetail WITH EMPTY KEY.
    details = VALUE #( ( projectId = `P1` sponsor = `Marketing` costCenter = `CC-1000` approvedOn = today - 40 )
                       ( projectId = `P2` sponsor = `Logistics` costCenter = `CC-2000` )
                       ( projectId = `P4` sponsor = `Sales`     costCenter = `CC-3000` approvedOn = today - 95 ) ).
    LOOP AT project_rows INTO DATA(further) WHERE projectId(1) = `V`.
      IF sy-tabix MOD 2 = 0.
        APPEND VALUE #( projectId = further-projectId sponsor = |Sponsor { sy-tabix MOD 50 }| costCenter = `CC-9000` ) TO details.
      ENDIF.
    ENDLOOP.

    " the steps of P1 are a tree
    DATA steps TYPE STANDARD TABLE OF zr_acapdemostep WITH EMPTY KEY.
    steps = VALUE #( projectId = `P1`
      ( stepId = '10000000000000000000000000000001' title = `Concept` )
      ( stepId = '10000000000000000000000000000002' title = `Interviews`     parentStepId = '10000000000000000000000000000001' )
      ( stepId = '10000000000000000000000000000003' title = `Sales team`     parentStepId = '10000000000000000000000000000002' )
      ( stepId = '10000000000000000000000000000004' title = `Implementation` ) ).

    DELETE FROM zr_acapdemostep.
    INSERT zr_acapdemostep FROM TABLE @steps.
    DELETE FROM zr_acapdemotask.
    DELETE FROM zr_acapdemoprojectdetail.
    DELETE FROM zr_acapdemoproject.
    DELETE FROM zr_acapdemotag.
    DELETE FROM zr_acapdemomemo.
    DELETE FROM zr_acapdemofile.
    INSERT zr_acapdemoproject FROM TABLE @project_rows.
    INSERT zr_acapdemotask FROM TABLE @task_rows.
    INSERT zr_acapdemotag FROM TABLE @tags.
    INSERT zr_acapdemomemo FROM TABLE @memos.
    INSERT zr_acapdemofile FROM TABLE @files.
    INSERT zr_acapdemoprojectdetail FROM TABLE @details.
    INSERT zr_acapdemostatus FROM TABLE @statuses ACCEPTING DUPLICATE KEYS.
    INSERT zr_acapdemostatustext FROM TABLE @texts ACCEPTING DUPLICATE KEYS.
    " tickets start empty; their numbers go on and are not reused
    DELETE FROM zr_acapdemoticket.
    ticket_numbers( ).
    COMMIT WORK.

    res->type( `application/json` ).
    res->send( |\{"projects":{ lines( project_rows ) },"tasks":{ lines( task_rows ) },"tags":{ lines( tags ) },|
            && |"memos":{ lines( memos ) },"files":{ lines( files ) }\}| ).
  ENDMETHOD.


  METHOD projects.
    result = VALUE #(
      ( projectId = `P1` name = `Website relaunch`      startDate = today - 30 endDate = today + 60  budget = 45000 )
      ( projectId = `P2` name = `New warehouse system`  startDate = today + 14 endDate = today + 240 budget = 250000 )
      ( projectId = `P3` name = `Staff training 2027`   startDate = today - 10 endDate = today + 20  budget = 12000 )
      ( projectId = `P4` name = `Mobile app for sales`  startDate = today - 90 endDate = today - 5   budget = 98000 )
      ( projectId = `P5` name = `Data centre move`      startDate = today + 45 endDate = today + 120 budget = 180000 ) ).

    DATA(now) = utclong_current( ).
    DATA(user) = cl_abap_context_info=>get_user_technical_name( ).
    LOOP AT result ASSIGNING FIELD-SYMBOL(<project>).
      " the same rules as a create through the service: duration, and status from the budget
      zcl_acap_demo_project_handler=>apply( EXPORTING create = abap_true CHANGING row = <project> ).
      IF <project>-projectId = `P4`.
        <project>-status = 'A'.
      ENDIF.
      <project>-createdAt = now.
      <project>-changedAt = now.
      <project>-createdBy = user.
      <project>-changedBy = user.
    ENDLOOP.
  ENDMETHOD.


  METHOD tasks.
    result = VALUE #(
      ( projectId = `P1` taskNo = '0001' title = `Agree the design`        effort = 5  done = 'X' doneOn = today - 20 )
      ( projectId = `P1` taskNo = '0002' title = `Build the page templates` effort = 12 done = 'X' doneOn = today - 6 )
      ( projectId = `P1` taskNo = '0003' title = `Move the content`        effort = 8 )
      ( projectId = `P1` taskNo = '0004' title = `Test on phones`          effort = 3 )
      ( projectId = `P1` taskNo = '0005' title = `Go live`                 effort = 1 )
      ( projectId = `P2` taskNo = '0001' title = `Collect requirements`    effort = 10 )
      ( projectId = `P2` taskNo = '0002' title = `Choose the scanners`     effort = 4 )
      ( projectId = `P2` taskNo = '0003' title = `Plan the data migration` effort = 9 )
      ( projectId = `P2` taskNo = '0004' title = `Train the warehouse team` effort = 6 )
      ( projectId = `P3` taskNo = '0001' title = `Book the trainer`        effort = 1  done = 'X' doneOn = today - 8 )
      ( projectId = `P3` taskNo = '0002' title = `Invite the staff`        effort = 1 )
      ( projectId = `P3` taskNo = '0003' title = `Prepare the material`    effort = 4 )
      ( projectId = `P4` taskNo = '0001' title = `Prototype`               effort = 8  done = 'X' doneOn = today - 60 )
      ( projectId = `P4` taskNo = '0002' title = `Offline mode`            effort = 13 done = 'X' doneOn = today - 25 )
      ( projectId = `P4` taskNo = '0003' title = `Roll out to sales`       effort = 2  done = 'X' doneOn = today - 7 )
      ( projectId = `P5` taskNo = '0001' title = `Inventory of servers`    effort = 5 )
      ( projectId = `P5` taskNo = '0002' title = `Order the new racks`     effort = 2 )
      ( projectId = `P5` taskNo = '0003' title = `Plan the weekend move`   effort = 6 ) ).
  ENDMETHOD.


  METHOD ticket_numbers.
    TRY.
        cl_numberrange_intervals=>read( EXPORTING object = 'ZACAP_DEMO' IMPORTING interval = DATA(existing) ).
        IF line_exists( existing[ nrrangenr = '01' ] ).
          RETURN.
        ENDIF.
        cl_numberrange_intervals=>create(
          EXPORTING object   = 'ZACAP_DEMO'
                    interval = VALUE #( ( nrrangenr = '01' fromnumber = '000000000001' tonumber = '000000999999' ) )
          IMPORTING error    = DATA(failed) ).
        IF failed IS NOT INITIAL.
          RAISE EXCEPTION zcx_axp_http_error=>internal( message = `The number range interval could not be created` ).
        ENDIF.
      CATCH cx_nr_object_not_found cx_nr_subobject cx_number_ranges INTO DATA(error).
        RAISE EXCEPTION zcx_axp_http_error=>internal( message = error->get_text( ) ).
    ENDTRY.
  ENDMETHOD.


  METHOD volume.
    DATA(now) = utclong_current( ).
    DATA(user) = cl_abap_context_info=>get_user_technical_name( ).
    DO count TIMES.
      DATA(n) = sy-index.
      DATA(row) = VALUE zr_acapdemoproject( projectId = |V{ n WIDTH = 6 ALIGN = RIGHT PAD = `0` }|
                                            name      = |Volume project { n }|
                                            startDate = today + n MOD 100
                                            endDate   = today + n MOD 100 + 30
                                            budget    = ( n MOD 200 ) * 1000
                                            createdAt = now
                                            changedAt = now
                                            createdBy = user
                                            changedBy = user ).
      zcl_acap_demo_project_handler=>apply( EXPORTING create = abap_true CHANGING row = row ).
      APPEND row TO projects.
      DO per TIMES.
        APPEND VALUE #( projectId = row-projectId
                        taskNo    = sy-index
                        title     = |Task { sy-index } of project { n }|
                        effort    = ( n + sy-index ) MOD 13 + 1 ) TO tasks.
      ENDDO.
    ENDDO.
  ENDMETHOD.


  METHOD bytes.
    result = cl_abap_conv_codepage=>create_out( )->convert( text ).
  ENDMETHOD.

ENDCLASS.
