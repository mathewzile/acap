*"* use this source file for your ABAP unit test classes
CLASS lcl_setup DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.

CLASS lcl_setup IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/projects` handler = NEW zcl_acap_demo_service( ) ).
  ENDMETHOD.
ENDCLASS.


" a @numberrange that the model has to refuse: on a field that is no key, or together with @upsert
CLASS lcl_wrong_range DEFINITION INHERITING FROM zcl_acap_service FINAL.
  PUBLIC SECTION.
    CLASS-DATA upsert TYPE abap_bool.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_wrong_range IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = COND #(
      WHEN upsert = abap_true
      THEN VALUE #( ( `service Wrong` ) ( `@upsert` ) ( `entity Tickets as projection on ZR_ACAPDemoTicket` )
                    ( `  key ticketId @numberrange: 'ZACAP_DEMO'` ) )
      ELSE VALUE #( ( `service Wrong` ) ( `entity Tickets as projection on ZR_ACAPDemoTicket` ) ( `  key ticketId` )
                    ( `  title @numberrange: ['ZACAP_DEMO', '01']` ) ) ).
  ENDMETHOD.
ENDCLASS.

CLASS lcl_wrong_setup DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.

CLASS lcl_wrong_setup IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/wrong` handler = NEW lcl_wrong_range( ) ).
  ENDMETHOD.
ENDCLASS.


" keeps the jobs in memory: nothing is committed or scheduled, the test runs them itself
CLASS lcl_jobs DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_acap_async_store.
    CLASS-DATA jobs TYPE STANDARD TABLE OF zif_acap_async_store=>ty_job WITH EMPTY KEY.
ENDCLASS.

CLASS lcl_jobs IMPLEMENTATION.
  METHOD zif_acap_async_store~queue.
    APPEND job TO jobs.
  ENDMETHOD.
  METHOD zif_acap_async_store~read.
    result = VALUE #( jobs[ id = id ] OPTIONAL ).
  ENDMETHOD.
  METHOD zif_acap_async_store~begin.
    jobs[ id = id ]-state = zif_acap_async_store=>state-running.
  ENDMETHOD.
  METHOD zif_acap_async_store~finish.
    jobs[ id = id ]-state = zif_acap_async_store=>state-done.
    jobs[ id = id ]-reply = reply.
  ENDMETHOD.
  METHOD zif_acap_async_store~remove.
    DELETE jobs WHERE id = id.
  ENDMETHOD.
  METHOD zif_acap_async_store~rollback.
    " the mock rows of the test are rolled back by its teardown
  ENDMETHOD.
ENDCLASS.

CLASS lcl_async_setup DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.

CLASS lcl_async_setup IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/projects` handler = NEW zcl_acap_demo_service( jobs = NEW lcl_jobs( ) ) ).
  ENDMETHOD.
ENDCLASS.


" a handler that calls another service from ABAP and goes on when that call is refused
CLASS lcl_calls_inside DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_acap_handler.
    "! the entity set the inner POST goes to, with an entity that lacks a required field
    CLASS-DATA target TYPE string.
ENDCLASS.

CLASS lcl_calls_inside IMPLEMENTATION.
  METHOD zif_acap_handler~handle.
    DATA(inner) = NEW zcl_acap_client( service = NEW zcl_acap_demo_service( ) request = context->request ).
    TRY.
        inner->create( path = target
                       body = zcl_axp_json_tree=>parse( COND #( WHEN target = `Projects` THEN `{"projectId":"UT_C9"}`
                                                                ELSE `{"categoryId":"UT_C9"}` ) ) ).
      CATCH zcx_axp_http_error.
        " caught on purpose
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

CLASS lcl_caller DEFINITION INHERITING FROM zcl_acap_service FINAL.
  PUBLIC SECTION.
    METHODS constructor.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_caller IMPLEMENTATION.
  METHOD constructor.
    super->constructor( ).
    register( phase   = zif_acap_handler=>phase-before
              entity  = `Tags`
              event   = zif_acap_handler=>event-create
              handler = NEW lcl_calls_inside( ) ).
  ENDMETHOD.

  METHOD zif_acap_service~define.
    result = VALUE #( ( `service Caller` )
                      ( `entity Tags as projection on ZR_ACAPDemoTag` )
                      ( `  key tagId` )
                      ( `  tagText` ) ).
  ENDMETHOD.
ENDCLASS.

CLASS lcl_caller_setup DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.

CLASS lcl_caller_setup IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/caller` handler = NEW lcl_caller( ) ).
  ENDMETHOD.
ENDCLASS.


" counts from 42 in place of the number range object
CLASS lcl_numbers DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_acap_numbers.
  PRIVATE SECTION.
    " static: the service, and this object with it, is made new for each request
    CLASS-DATA last TYPE i VALUE 41.
ENDCLASS.

CLASS lcl_numbers IMPLEMENTATION.
  METHOD zif_acap_numbers~next.
    IF subobject IS SUPPLIED AND subobject IS NOT INITIAL.
      result = |9{ subobject }|.
      RETURN.
    ENDIF.
    last = last + 1.
    result = |{ last }|.
  ENDMETHOD.
ENDCLASS.

CLASS lcl_ticket_setup DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.

CLASS lcl_ticket_setup IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/projects` handler = NEW zcl_acap_demo_service( numbers = NEW lcl_numbers( ) ) ).
  ENDMETHOD.
ENDCLASS.


" the same table without @Core.MediaType: content is then an ordinary binary property
CLASS lcl_blobs DEFINITION INHERITING FROM zcl_acap_service FINAL.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS lcl_blobs IMPLEMENTATION.
  METHOD zif_acap_service~define.
    numbers = NEW lcl_numbers( ).
    result = VALUE #( ( `service Blobs` ) ( `entity Blobs as projection on ZR_ACAPDemoFile` ) ( `  key fileId` )
                      " an entity that is its content
                      ( `@odata.mediaStream: content` )
                      ( `entity Docs as projection on ZR_ACAPDemoFile` ) ( `  key fileId @numberrange: ['ZANY', '01', fileName]` )
                      ( `  fileName` ) ( `  mimeType` ) ( `  content @Core.MediaType: mimeType` )
                      ( `@odata.mediaStream: content` )
                      ( `entity Pictures as projection on ZR_ACAPDemoFile` ) ( `  key fileId @numberrange: ['ZANY', '01']` )
                      ( `  mimeType` )
                      ( `  content @Core.MediaType: mimeType @Core.AcceptableMediaTypes: ['image/png'] @Validation.Maximum: '12'` ) ).
    max_media_size = 20.
  ENDMETHOD.
ENDCLASS.

CLASS lcl_blob_setup DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.

CLASS lcl_blob_setup IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/blobs` handler = NEW lcl_blobs( ) ).
  ENDMETHOD.
ENDCLASS.


" The demo service against mock data that the test writes itself. The ABAP SQL test double framework does not
" find table entities on this system (checked: 'Entity not found'), so the rows are inserted into the real table
" entities with ABAP SQL, and rolled back when the test ends. ACAP never commits, so nothing stays.
CLASS ltc_demo_with_mock_data DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS setup.
    METHODS teardown.
    METHODS key_comes_from_the_range FOR TESTING.
    METHODS action_runs_in_background FOR TESTING.
    METHODS restarted_job_reports_failure FOR TESTING.
    METHODS called_from_abap FOR TESTING RAISING zcx_axp_http_error.
    METHODS some_fields_of_a_table FOR TESTING RAISING zcx_axp_http_error.
    METHODS half_done_call_refuses_all FOR TESTING.
    METHODS bind_sets_the_link_fields FOR TESTING.
    METHODS delta_inside_a_patch FOR TESTING.
    METHODS delta_of_a_collection FOR TESTING.
    METHODS singleton_has_no_key FOR TESTING.
    METHODS singleton_without_a_row FOR TESTING.
    METHODS enum_takes_listed_values FOR TESTING.
    METHODS wrong_declarations FOR TESTING RAISING zcx_acap_declaration.
    METHODS categories.
    METHODS patch IMPORTING url             TYPE string
                            body            TYPE string
                  RETURNING VALUE(result)   TYPE REF TO zcl_axp_test_response.
    METHODS wrong_numberrange_is_refused FOR TESTING.
    METHODS query_options_in_the_body FOR TESTING.
    METHODS query_method FOR TESTING.
    METHODS reads_the_mock_data FOR TESTING.
    METHODS writes_through_navigation FOR TESTING.
    METHODS upsert_and_authorization FOR TESTING.
    METHODS upload_is_checked FOR TESTING.
    METHODS stream_in_parts FOR TESTING.
    METHODS media_entity FOR TESTING.
    METHODS upload_stays_bytes FOR TESTING.
    METHODS view_entity_is_read_only FOR TESTING.
    METHODS virtual_is_filled FOR TESTING.
    METHODS text_follows_language FOR TESTING.
    METHODS not_modified_only_if_true FOR TESTING.
    METHODS apply_shows_null FOR TESTING.
    METHODS value_of IMPORTING url           TYPE string
                     RETURNING VALUE(result) TYPE string.
    METHODS stream_goes_up_and_down FOR TESTING.
    METHODS stream_is_not_in_the_row FOR TESTING.
    METHODS binary_value_is_raw FOR TESTING.
    METHODS client RETURNING VALUE(result) TYPE REF TO zcl_axp_test_client.
ENDCLASS.


CLASS ltc_demo_with_mock_data IMPLEMENTATION.

  METHOD key_comes_from_the_range.
    " the numbers are the test's own: no interval is used up and none is needed
    DATA(numbered) = NEW zcl_axp_test_client( app_setup = NEW lcl_ticket_setup( ) ).
    DATA(json) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `application/json` ) ).
    " an empty key counts as not sent
    DATA(created) = numbered->request( method = `POST` url = `/projects/Tickets` headers = json
                                       body = `{"ticketId":"","title":"a"}` )->expect_status( 201 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = created->body sub = `"ticketId":"000000000042"` ) >= 0 ) ).
    numbered->request( method = `POST` url = `/projects/Tickets` headers = json body = `{"title":"b"}` )->expect_status( 201 ).
    SELECT ticketId FROM zr_acapdemoticket WHERE ticketId IN ('000000000042', '000000000043')
      INTO TABLE @DATA(stored).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( stored ) ).
    " a number of the client's own is refused. Last, because a refusal rolls back the rows too
    DATA(refused) = numbered->request( method = `POST` url = `/projects/Tickets` headers = json
                                       body = `{"ticketId":"999","title":"c"}` )->expect_status( 400 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = refused->body sub = `"target":"ticketId"` ) >= 0 ) ).
  ENDMETHOD.

  METHOD action_runs_in_background.
    CLEAR lcl_jobs=>jobs.
    DATA(later) = NEW zcl_axp_test_client( app_setup = NEW lcl_async_setup( ) ).
    later->request( method  = `POST` url = `/projects/Projects('UT_P1')/Approve` body = `{"reason":"ok"}`
                    headers = VALUE #( ( name = `content-type` value = `application/json` )
                                       ( name = `prefer` value = `respond-async` ) ) )->expect_status( 202 ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lcl_jobs=>jobs ) ).
    DATA(id) = lcl_jobs=>jobs[ 1 ]-id.
    DATA(monitor) = `/projects/$async/` && id.
    later->get( monitor )->expect_status( 202 ).

    zcl_acap_async_job=>run( id = id store = NEW lcl_jobs( ) ).
    DATA(done) = later->get( monitor )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = done->body sub = `HTTP/1.1 200` ) = 0 )
                                      msg = done->body ).

    later->request( method = `DELETE` url = monitor )->expect_status( 204 ).
    later->get( monitor )->expect_status( 404 ).

    " a function too
    CLEAR lcl_jobs=>jobs.
    later->request( method = `GET` url = `/projects/TotalBudget()` headers = VALUE #( ( name = `prefer` value = `respond-async` ) ) )->expect_status( 202 ).
    id = lcl_jobs=>jobs[ 1 ]-id.
    zcl_acap_async_job=>run( id = id store = NEW lcl_jobs( ) ).
    done = later->get( `/projects/$async/` && id )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( done->body CS `HTTP/1.1 200` ) msg = done->body ).
  ENDMETHOD.

  METHOD restarted_job_reports_failure.
    " as left behind by a run that dumped
    lcl_jobs=>jobs = VALUE #( ( id = `J1` state = zif_acap_async_store=>state-running ) ).
    zcl_acap_async_job=>run( id = `J1` store = NEW lcl_jobs( ) ).
    cl_abap_unit_assert=>assert_equals( exp = zif_acap_async_store=>state-done act = lcl_jobs=>jobs[ 1 ]-state ).
    cl_abap_unit_assert=>assert_equals( exp = 500 act = lcl_jobs=>jobs[ 1 ]-reply-status ).
    " and a result that is there stays
    lcl_jobs=>jobs[ 1 ]-reply-status = 204.
    zcl_acap_async_job=>run( id = `J1` store = NEW lcl_jobs( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 204 act = lcl_jobs=>jobs[ 1 ]-reply-status ).
  ENDMETHOD.

  METHOD called_from_abap.
    DATA(projects) = NEW zcl_acap_client( NEW zcl_acap_demo_service( ) ).
    DATA(created) = projects->create( path = `Categories`
                                      body = zcl_axp_json_tree=>parse( `{"categoryId":"UT_C1","name":"One"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `One` act = created->get( `name` )->as_string( ) ).
    " etag * : whatever state the row is in
    projects->update( path = `Categories('UT_C1')` etag = `*`
                      body = zcl_axp_json_tree=>parse( `{"name":"Uno"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Uno`
                                        act = projects->get( `Categories('UT_C1')` )->get( `name` )->as_string( ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = `1` act = projects->get_text( `Categories/$count?$filter=categoryId eq 'UT_C1'` ) ).
    projects->delete( path = `Categories('UT_C1')` etag = `*` ).
    TRY.
        projects->get( `Categories('UT_C1')` ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_axp_http_error INTO DATA(gone).
        cl_abap_unit_assert=>assert_equals( exp = 404 act = gone->status ).
    ENDTRY.
    cl_abap_unit_assert=>assert_not_bound( zcl_acap_client=>take_failure( ) ).
  ENDMETHOD.

  METHOD some_fields_of_a_table.
    DATA(projects) = NEW zcl_acap_client( NEW zcl_acap_demo_service( ) ).
    projects->create( path = `Projects`
                      body = zcl_axp_json_tree=>parse( `{"projectId":"UT_S1","name":"One","startDate":"2026-01-01",` &&
                                                       `"endDate":"2026-01-11","budget":5}` ) ).
    projects->update( path = `ProjectNames('UT_S1')` etag = `*`
                      body = zcl_axp_json_tree=>parse( `{"finishedOn":"2026-01-21"}` ) ).
    SELECT SINGLE name, endDate, budget, durationDays FROM zr_acapdemoproject WHERE projectId = 'UT_S1' INTO @DATA(stored).
    cl_abap_unit_assert=>assert_equals( exp = `One` act = stored-name ).
    cl_abap_unit_assert=>assert_equals( exp = '20260121' act = stored-endDate ).
    cl_abap_unit_assert=>assert_equals( exp = 5 act = stored-budget ).
    " the handler saw the hidden start date and worked out the hidden duration
    cl_abap_unit_assert=>assert_equals( exp = 20 act = stored-durationDays ).
  ENDMETHOD.

  METHOD half_done_call_refuses_all.
    DATA(api) = NEW zcl_axp_test_client( app_setup = NEW lcl_caller_setup( ) ).
    DATA(headers) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `application/json` ) ).
    " Categories refuses for the missing name before any handler or row: safe to catch
    lcl_calls_inside=>target = `Categories`.
    api->request( method = `POST` url = `/caller/Tags` body = `{"tagText":"UT one"}` headers = headers )->expect_status( 201 ).
    " Projects has a before handler, which ran: the whole request is refused with the inner error
    lcl_calls_inside=>target = `Projects`.
    api->request( method = `POST` url = `/caller/Tags` body = `{"tagText":"UT two"}` headers = headers )->expect_status( 400 ).
  ENDMETHOD.

  METHOD categories.
    DATA rows TYPE STANDARD TABLE OF zr_acapdemocategory WITH EMPTY KEY.
    rows = VALUE #( ( categoryId = `UT_A` name = `A` ) ( categoryId = `UT_B` name = `B` )
                    ( categoryId = `UT_C` name = `C` ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemocategory` data = rows ).
  ENDMETHOD.

  METHOD patch.
    result = client( )->request( method  = `PATCH` url = url body = body
                                 headers = VALUE #( ( name = `content-type` value = `application/json` )
                                                    ( name = `if-match` value = `*` ) ) ).
  ENDMETHOD.

  METHOD bind_sets_the_link_fields.
    categories( ).
    DATA(url) = `/projects/Categories('UT_B')`.
    patch( url = url body = `{"Parent@odata.bind":"Categories('UT_A')"}` )->expect_status( 200 ).
    SELECT SINGLE parentId FROM zr_acapdemocategory WHERE categoryId = 'UT_B' INTO @DATA(parent).
    cl_abap_unit_assert=>assert_equals( exp = `UT_A` act = |{ parent }| ).
    " the 4.01 form, with a full URL
    patch( url = url body = `{"Parent":{"@id":"https://host/projects/Categories('UT_C')"}}` )->expect_status( 200 ).
    SELECT SINGLE parentId FROM zr_acapdemocategory WHERE categoryId = 'UT_B' INTO @parent.
    cl_abap_unit_assert=>assert_equals( exp = `UT_C` act = |{ parent }| ).
    patch( url = url body = `{"Parent":null}` )->expect_status( 200 ).
    SELECT SINGLE parentId FROM zr_acapdemocategory WHERE categoryId = 'UT_B' INTO @parent.
    cl_abap_unit_assert=>assert_initial( parent ).
    " a refusal rolls back, so it comes last
    patch( url = url body = `{"Parent@odata.bind":"Categories('NOPE')"}` )->expect_status( 400 ).
  ENDMETHOD.

  METHOD delta_inside_a_patch.
    DATA(url) = `/projects/Projects('UT_P1')`.
    patch( url = url body = `{"Tasks@delta":[{"taskNo":"0001","title":"Changed"},{"taskNo":"0002","title":"New","effort":2}]}`
         )->expect_status( 200 ).
    SELECT taskNo, title FROM zr_acapdemotask WHERE projectId = 'UT_P1' ORDER BY taskNo INTO TABLE @DATA(tasks).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( tasks ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Changed` act = |{ tasks[ 1 ]-title }| ).
    patch( url = url body = `{"Tasks@delta":[{"@removed":{"reason":"deleted"},"taskNo":"0001"}]}` )->expect_status( 200 ).
    SELECT COUNT( * ) FROM zr_acapdemotask WHERE projectId = 'UT_P1' INTO @DATA(left).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = left ).
    patch( url = url body = `{"Tasks@delta":[{"@removed":{},"taskNo":"0099"}]}` )->expect_status( 404 ).
  ENDMETHOD.

  METHOD delta_of_a_collection.
    categories( ).
    patch( url = `/projects/Categories`
           body = `{"@context":"#$delta","value":[{"categoryId":"UT_A","name":"Renamed"},`
               && `{"categoryId":"UT_N","name":"New"},{"@removed":{},"@id":"Categories('UT_C')"}]}` )->expect_status( 204 ).
    SELECT categoryId, name FROM zr_acapdemocategory WHERE categoryId LIKE 'UT%' ORDER BY categoryId
      INTO TABLE @DATA(rows).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( rows ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Renamed` act = |{ rows[ 1 ]-name }| ).
    " without a delta payload PATCH still goes to one entity
    patch( url = `/projects/Categories` body = `{"name":"x"}` )->expect_status( 405 ).
  ENDMETHOD.

  METHOD singleton_has_no_key.
    " the first memo in key order: digits come before the keys of the other test data
    DATA memos TYPE STANDARD TABLE OF zr_acapdemomemo WITH EMPTY KEY.
    memos = VALUE #( ( memoId = `0UT` body = `Hello` ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemomemo` data = memos overwrite = abap_true ).

    DATA(read) = client( )->get( `/projects/FirstMemo` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = read->body sub = `$metadata#FirstMemo",` ) >= 0 )
                                      msg = read->body ).
    DATA(one) = client( )->get( `/projects/FirstMemo/body` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = one->body sub = `$metadata#FirstMemo/body"` ) >= 0 )
                                      msg = one->body ).
    patch( url = `/projects/FirstMemo` body = `{"body":"Changed"}` )->expect_status( 200 ).
    SELECT SINGLE body FROM zr_acapdemomemo WHERE memoId = '0UT' INTO @DATA(body).
    cl_abap_unit_assert=>assert_equals( exp = `Changed` act = body ).

    DATA(metadata) = client( )->get( `/projects/$metadata` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = metadata->body
                                                     sub = `<Singleton Name="FirstMemo" Type="Projects.FirstMemo">` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = metadata->body
                                                     sub = `<PropertyValue Property="Value" String="ERRORS"/>` ) >= 0 ) ).

    client( )->get( `/projects/FirstMemo('0UT')` )->expect_status( 400 ).
    client( )->get( `/projects/FirstMemo/$count` )->expect_status( 400 ).
    " a refusal rolls back the row of the test too, and without any memo the answer would be 404
    zcl_acap_mock=>insert( table = `zr_acapdemomemo` data = memos overwrite = abap_true ).
    client( )->request( method = `DELETE` url = `/projects/FirstMemo` )->expect_status( 405 ).
  ENDMETHOD.

  METHOD singleton_without_a_row.
    DELETE FROM zr_acapdemomemo.
    client( )->get( `/projects/FirstMemo` )->expect_status( 204 ).
    client( )->get( `/projects/FirstMemo/body` )->expect_status( 404 ).
    " the refusal rolled back, the delete too
    DELETE FROM zr_acapdemomemo.
    patch( url = `/projects/FirstMemo` body = `{"body":"x"}` )->expect_status( 404 ).
  ENDMETHOD.

  METHOD enum_takes_listed_values.
    DATA(json) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `application/json` ) ).
    client( )->request( method = `POST` url = `/projects/LogSwitches` headers = json
                        body = `{"scope":"USER","value":"UT_U","logLevel":"ERRORS"}` )->expect_status( 201 ).
    DATA(refused) = client( )->request( method = `POST` url = `/projects/LogSwitches` headers = json
                        body = `{"scope":"USER","value":"UT_V","logLevel":"errors"}` )->expect_status( 400 ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = refused->body sub = `"target":"logLevel"` ) >= 0 )
                                      msg = refused->body ).
  ENDMETHOD.

  METHOD wrong_declarations.
    " texts and numbers; a name alone is its own value
    DATA(parsed) = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `entity A as projection on t` ) ( `  key k` )
                                                    ( `  flag @assert.range enum { None = ''; X }` )
                                                    ( `  state enum { On = 1; Off = 2; } @assert.range` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( parsed-entities[ 1 ]-enums[ 1 ]-values ) ).
    cl_abap_unit_assert=>assert_equals( exp = `X` act = parsed-entities[ 1 ]-enums[ 1 ]-values[ 2 ]-value ).
    cl_abap_unit_assert=>assert_equals( exp = `Off` act = parsed-entities[ 1 ]-enums[ 2 ]-values[ 2 ]-name ).
    " an empty list, a value with a space, a singleton that can be created
    DATA(head) = VALUE string_table( ( `service S` ) ).
    DATA(wrong) = VALUE string_table( ( `flag @assert.range enum { }` ) ( `flag @assert.range enum { A = 'A B' }` ) ).
    LOOP AT wrong INTO DATA(line).
      TRY.
          zcl_acap_parser=>parse( VALUE #( ( LINES OF head ) ( `entity A as projection on t` ) ( `  key k` ) ( line ) ) ).
          cl_abap_unit_assert=>fail( line ).
        CATCH zcx_acap_declaration.
      ENDTRY.
    ENDLOOP.
    TRY.
        zcl_acap_model=>build(
          declaration = zcl_acap_parser=>parse( VALUE #( ( `service S` ) ( `@odata.singleton @Capabilities.InsertRestrictions.Insertable` )
                                                         ( `entity Memos as projection on ZR_ACAPDemoMemo` ) ( `  key memoId` ) ) )
          reader      = NEW zcl_acap_meta_rtti( ) ).
        cl_abap_unit_assert=>fail( ).
      CATCH zcx_acap_declaration.
    ENDTRY.
  ENDMETHOD.

  METHOD wrong_numberrange_is_refused.
    " a wrong declaration is the developer's mistake: 500 on the first request
    DATA(wrong) = NEW zcl_axp_test_client( app_setup = NEW lcl_wrong_setup( ) ).
    lcl_wrong_range=>upsert = abap_false.
    wrong->get( `/wrong/$metadata` )->expect_status( 500 ).
    lcl_wrong_range=>upsert = abap_true.
    wrong->get( `/wrong/$metadata` )->expect_status( 500 ).
  ENDMETHOD.

  METHOD query_options_in_the_body.
    DATA(url) = `/projects/Projects/$query`.
    DATA(plain) = client( )->request( method = `POST` url = url
                    body = `$filter=projectId%20eq%20'UT_P1'&$select=name`
                    headers = VALUE #( ( name = `content-type` value = `text/plain` ) ) )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = plain->body sub = `"name":"One"` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = plain->body sub = `"@odata.context":"../$metadata` ) >= 0 ) ).

    " options of the URL and of the body count together
    DATA(form) = client( )->request( method = `POST` url = url && `?$select=name`
                   body = `$filter=projectId+eq+'UT_P1'`
                   headers = VALUE #( ( name = `content-type` value = `application/x-www-form-urlencoded` ) ) )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = form->body sub = `"name":"One"` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = form->body sub = `"budget"` ) < 0 ) ).

    DATA(json) = client( )->request( method = `POST` url = url
                   body = `{"$filter":"projectId eq 'UT_P1' and name ne 'A&B'","$select":"name","$top":1}`
                   headers = VALUE #( ( name = `content-type` value = `application/json` ) ) )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = json->body sub = `"name":"One"` ) >= 0 ) ).

    client( )->get( url )->expect_status( 405 ).
    client( )->request( method = `POST` url = url body = `<a/>`
                        headers = VALUE #( ( name = `content-type` value = `application/xml` ) ) )->expect_status( 415 ).
    client( )->request( method = `POST` url = url body = `$filter=name eq 'One'`
                        headers = VALUE #( ( name = `content-type` value = `text/plain` ) ) )->expect_status( 400 ).
  ENDMETHOD.

  METHOD query_method.
    DATA(headers) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `text/plain` )
                                                      ( name = `odata-maxversion` value = `4.02` ) ).
    DATA(response) = client( )->request( method = `QUERY` url = `/projects/Projects` body = `$select=name`
                                         headers = headers )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `"name":"One"` ) >= 0 ) ).
  ENDMETHOD.

  METHOD setup.
    DATA projects TYPE STANDARD TABLE OF zr_acapdemoproject WITH EMPTY KEY.
    projects = VALUE #( ( projectId = `UT_P1` name = `One` startDate = '20270101' endDate = '20270110' budget = 10 status = `N` ) ).
    " a key that exists is an error, not a silent change
    zcl_acap_mock=>insert( table = `zr_acapdemoproject` data = projects ).
    DATA tasks TYPE STANDARD TABLE OF zr_acapdemotask WITH EMPTY KEY.
    tasks = VALUE #( ( projectId = `UT_P1` taskNo = `0001` title = `First` effort = 1 ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemotask` data = tasks ).
    DATA statuses TYPE STANDARD TABLE OF zr_acapdemostatus WITH EMPTY KEY.
    statuses = VALUE #( ( status = `N` text = `New` ) ( status = `R` text = `In review` ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemostatus` data = statuses overwrite = abap_true ).
    DATA texts TYPE STANDARD TABLE OF zr_acapdemostatustext WITH EMPTY KEY.
    texts = VALUE #( ( status = `N` locale = `en` text = `New` )
                     ( status = `N` locale = `de` text = `Neu` )
                     ( status = `R` locale = `en` text = `In review` ) ).
    " overwrite: the system may already hold these texts; discard in teardown gives them back as they were
    zcl_acap_mock=>insert( table = `zr_acapdemostatustext` data = texts overwrite = abap_true ).
  ENDMETHOD.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

  METHOD client.
    result = NEW #( app_setup = NEW lcl_setup( ) ).
  ENDMETHOD.

  METHOD reads_the_mock_data.
    DATA(response) = client( )->get( `/projects/Projects('UT_P1')?$expand=Tasks($select=title)&$select=name` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `"name":"One"` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `"title":"First"` ) >= 0 ) ).
  ENDMETHOD.

  METHOD view_entity_is_read_only.
    " a CDS view entity: read as the table entities are, no write
    DATA(response) = client( )->get( `/projects/ProjectEffort('UT_P1')` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `"taskCount":1` ) >= 0 ) ).
    client( )->request( method = `DELETE` url = `/projects/ProjectEffort('UT_P1')` )->expect_status( 405 ).
    client( )->request( method = `POST` url = `/projects/ProjectEffort` body = `{}`
                        headers = VALUE #( ( name = `content-type` value = `application/json` ) ) )->expect_status( 405 ).
  ENDMETHOD.

  METHOD virtual_is_filled.
    " openTasks is no column: the after read handler counts the tasks that are not done
    DATA(response) = client( )->get( `/projects/Projects('UT_P1')?$select=name,openTasks` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `"openTasks":1` ) >= 0 ) ).
    client( )->get( `/projects/Projects?$filter=openTasks gt 0` )->expect_status( 400 ).
    client( )->get( `/projects/Projects?$orderby=openTasks` )->expect_status( 400 ).
  ENDMETHOD.

  METHOD text_follows_language.
    " the text of the status in the language of Accept-Language, else the default language (en)
    DATA(url) = `/projects/Projects('UT_P1')?$select=statusText`.
    DATA(de) = client( )->request( method = `GET` url = url
                 headers = VALUE #( ( name = `accept-language` value = `de-CH, de;q=0.9, en;q=0.5` ) ) )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = de->body sub = `"statusText":"Neu"` ) >= 0 ) ).
    DATA(fr) = client( )->request( method = `GET` url = url
                 headers = VALUE #( ( name = `accept-language` value = `fr` ) ) )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = fr->body sub = `"statusText":"New"` ) >= 0 ) ).
    DATA(none) = client( )->get( url )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = none->body sub = `"statusText":"New"` ) >= 0 ) ).
  ENDMETHOD.

  METHOD not_modified_only_if_true.
    DATA(created) = client( )->request( method = `POST` url = `/projects/Projects`
      body = `{"projectId":"UT_N1","name":"One","startDate":"2026-01-01","endDate":"2026-01-11","sponsor":"First"}`
      headers = VALUE #( ( name = `content-type` value = `application/json` ) ) )->expect_status( 201 ).
    FIND PCRE `W/\\"([^\\]+)\\"` IN created->body SUBMATCHES DATA(stamp).
    cl_abap_unit_assert=>assert_subrc( ).
    DATA(known) = VALUE zif_axp_adapter=>ty_fields( ( name = `if-none-match` value = |W/"{ stamp }"| ) ).
    DATA(url) = `/projects/Projects('UT_N1')`.
    " only what the tag speaks of
    client( )->request( method = `GET` url = url && `?$select=name,budget` headers = known )->expect_status( 304 ).
    " a field of another entity, the text in a language, a virtual property, children: they change without the tag
    LOOP AT VALUE string_table( ( `` ) ( `?$select=sponsor` ) ( `?$select=statusText` ) ( `?$select=openTasks` )
                                ( `?$select=name&$expand=Tasks` ) ) INTO DATA(query).
      client( )->request( method = `GET` url = url && query headers = known )->expect_status( 200 ).
    ENDLOOP.
  ENDMETHOD.

  METHOD value_of.
    result = substring_after( val = client( )->get( url )->expect_status( 200 )->body sub = `"value":` ).
  ENDMETHOD.

  METHOD apply_shows_null.
    " no rows: nothing to add up or compare, but the counts are 0
    cl_abap_unit_assert=>assert_equals(
      exp = `[{"lo":null,"av":null,"su":null,"di":0,"n":0}]}`
      act = value_of( `/projects/Tasks?$apply=filter(projectId eq 'UT_NONE')/aggregate(effort with min as lo,` &&
                      `effort with average as av,effort with sum as su,effort with countdistinct as di,$count as n)` ) ).

    " UT_P1 has no details, UT_P2 an empty sponsor, UT_P3 a sponsor
    DATA projects TYPE STANDARD TABLE OF zr_acapdemoproject WITH EMPTY KEY.
    projects = VALUE #( name = `x` ( projectId = `UT_P2` ) ( projectId = `UT_P3` ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemoproject` data = projects ).
    DATA details TYPE STANDARD TABLE OF zr_acapdemoprojectdetail WITH EMPTY KEY.
    details = VALUE #( ( projectId = `UT_P2` ) ( projectId = `UT_P3` sponsor = `A` ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemoprojectdetail` data = details ).
    DATA(groups) = `/projects/Projects?$apply=filter(startswith(projectId,'UT_P'))/groupby((sponsor),aggregate($count as n))`.
    DATA(all) = value_of( groups ).
    LOOP AT VALUE string_table( ( `{"sponsor":null,"n":1}` ) ( `{"sponsor":"","n":1}` ) ( `{"sponsor":"A","n":1}` ) ) INTO DATA(group).
      cl_abap_unit_assert=>assert_true( act = xsdbool( all CS group ) msg = all ).
    ENDLOOP.
    " later steps see it as null too
    cl_abap_unit_assert=>assert_equals( exp = `[{"sponsor":null,"n":1}]}` act = value_of( groups && `/filter(sponsor eq null)` ) ).
    DATA(others) = value_of( groups && `/filter(sponsor ne 'A')` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( others CS `"sponsor":null` AND others CS `"sponsor":""` ) msg = others ).
    " a total beside the groups, a computed value, and a path over an association
    DATA(both) = value_of( groups && `/concat(identity,aggregate(n with sum as n))` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( both CS `{"sponsor":null,"n":1}` AND both CS `{"n":3}` ) msg = both ).
    DATA(computed) = value_of( groups && `/compute(concat(sponsor,'x') as c)` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( computed CS `"c":null` AND computed CS `"c":"x"` ) msg = computed ).
    cl_abap_unit_assert=>assert_equals(
      exp = `[{"Project":{"sponsor":null},"n":1}]}`
      act = value_of( `/projects/Tasks?$apply=filter(projectId eq 'UT_P1')/groupby((Project/sponsor),aggregate($count as n))` ) ).
    " a field of the entity itself is not null when it is empty
    cl_abap_unit_assert=>assert_equals(
      exp = `[{"createdBy":""}]}`
      act = value_of( `/projects/Projects?$apply=filter(projectId eq 'UT_P1')/groupby((createdBy))` ) ).
  ENDMETHOD.

  METHOD stream_goes_up_and_down.
    DATA files TYPE STANDARD TABLE OF zr_acapdemofile WITH EMPTY KEY.
    files = VALUE #( ( fileId = `UT_F1` fileName = `note ü.txt` ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemofile` data = files ).
    DATA(url) = `/projects/Files('UT_F1')/content`.
    DATA(any) = VALUE zif_axp_adapter=>ty_fields( ( name = `if-match` value = `*` ) ).
    client( )->request( method = `PUT` url = url body = `hello`
                        headers = VALUE #( BASE any ( name = `content-type` value = `text/plain` ) ) )->expect_status( 204 ).
    SELECT SINGLE mimeType, content FROM zr_acapdemofile WHERE fileId = 'UT_F1' INTO @DATA(stored).
    cl_abap_unit_assert=>assert_equals( exp = `text/plain` act = |{ stored-mimeType }| ).
    cl_abap_unit_assert=>assert_equals( exp = CONV xstring( `68656C6C6F` ) act = stored-content ).

    " the fake response keeps the bytes; the test client only the text
    DATA(adapter) = NEW zcl_axp_adapter_fake( method = `GET` path = url headers = VALUE #( ( name = `accept` value = `text/plain` ) ) ).
    zcl_axp_app=>create( setup = NEW lcl_setup( ) )->handle( adapter ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = adapter->status ).
    cl_abap_unit_assert=>assert_equals( exp = stored-content act = adapter->response_binary ).
    DATA(sent) = ``.
    LOOP AT adapter->response_headers INTO DATA(header).
      sent = |{ sent }{ to_lower( header-name ) }: { header-value }\n|.
    ENDLOOP.
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = sent sub = `content-type: text/plain` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = sent sub = `x-content-type-options: nosniff` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = sent sub = `filename="note _.txt"; filename*=UTF-8''note%20%c3%bc.txt` case = abap_false ) >= 0 ) ).

    " a PUT of the row resets what it leaves out, but not the stream and its media type
    client( )->request( method = `PUT` url = `/projects/Files('UT_F1')` body = `{"fileName":"b.txt"}`
                        headers = VALUE #( BASE any ( name = `content-type` value = `application/json` ) ) )->expect_status( 200 ).
    SELECT SINGLE mimeType, content FROM zr_acapdemofile WHERE fileId = 'UT_F1' INTO @DATA(kept).
    cl_abap_unit_assert=>assert_equals( exp = `text/plain` act = |{ kept-mimeType }| ).
    cl_abap_unit_assert=>assert_equals( exp = stored-content act = kept-content ).

    client( )->request( method = `DELETE` url = url headers = any )->expect_status( 204 ).
    client( )->get( url )->expect_status( 204 ).
    " the entity has an ETag: a change needs If-Match, as for any other property. Last, because a refusal
    " rolls back the mock rows too
    client( )->request( method = `PUT` url = url body = `hello`
                        headers = VALUE #( ( name = `content-type` value = `text/plain` ) ) )->expect_status( 428 ).
  ENDMETHOD.

  METHOD stream_is_not_in_the_row.
    DATA(json) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `application/json` ) ).
    " base64url in JSON: - and _ instead of + and /
    client( )->request( method = `POST` url = `/projects/Files` headers = json
                        body = `{"fileId":"UT_F2","mimeType":"text/plain","content":"-_8"}` )->expect_status( 201 ).
    SELECT SINGLE content FROM zr_acapdemofile WHERE fileId = 'UT_F2' INTO @DATA(content).
    cl_abap_unit_assert=>assert_equals( exp = CONV xstring( `FBFF` ) act = content ).
    DATA(response) = client( )->get( `/projects/Files('UT_F2')` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `"content"` ) < 0 ) ).
    client( )->get( `/projects/Files?$select=fileId,content` )->expect_status( 200 ).
    response = client( )->get( `/projects/$metadata` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `<Property Name="content" Type="Edm.Stream"/>` ) >= 0 ) ).
    DATA(eol) = cl_abap_char_utilities=>cr_lf.
    response = client( )->request( method = `POST` url = `/projects/$batch`
                 headers = VALUE #( ( name = `content-type` value = `multipart/mixed; boundary=b` ) )
                 body = |--b{ eol }Content-Type: application/http{ eol }Content-Transfer-Encoding: binary{ eol }{ eol }|
                     && |GET Files('UT_F2')/content HTTP/1.1{ eol }{ eol }{ eol }--b--{ eol }| )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `HTTP/1.1 501` ) >= 0 ) ).
    " refusals last: they roll back the rows of the test
    client( )->get( `/projects/Files?$filter=content eq null` )->expect_status( 400 ).
    client( )->get( `/projects/Files?$orderby=content` )->expect_status( 400 ).
  ENDMETHOD.

  METHOD binary_value_is_raw.
    DATA files TYPE STANDARD TABLE OF zr_acapdemofile WITH EMPTY KEY.
    files = VALUE #( ( fileId = `UT_F3` ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemofile` data = files ).
    DATA(blobs) = NEW zcl_axp_test_client( NEW lcl_blob_setup( ) ).
    DATA(url) = `/blobs/Blobs('UT_F3')/content/$value`.
    blobs->request( method = `PUT` url = url body = `hello`
                    headers = VALUE #( ( name = `content-type` value = `application/octet-stream` ) ) )->expect_status( 204 ).
    DATA(adapter) = NEW zcl_axp_adapter_fake( path = url ).
    zcl_axp_app=>create( setup = NEW lcl_blob_setup( ) )->handle( adapter ).
    cl_abap_unit_assert=>assert_equals( exp = 200 act = adapter->status ).
    cl_abap_unit_assert=>assert_equals( exp = CONV xstring( `68656C6C6F` ) act = adapter->response_binary ).
    " in JSON it is base64url
    DATA(response) = blobs->get( `/blobs/Blobs('UT_F3')/content` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `"value":"aGVsbG8="` ) >= 0 ) ).
  ENDMETHOD.

  METHOD stream_in_parts.
    DATA files TYPE STANDARD TABLE OF zr_acapdemofile WITH EMPTY KEY.
    files = VALUE #( ( fileId = `UT_F6` mimeType = `text/plain` content = `68656C6C6F` ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemofile` data = files ).
    TYPES: BEGIN OF ty_part,
             range  TYPE string,
             status TYPE i,
             bytes  TYPE xstring,
             says   TYPE string,
           END OF ty_part.
    DATA parts TYPE STANDARD TABLE OF ty_part WITH EMPTY KEY.
    parts = VALUE #( ( range = `bytes=1-2` status = 206 bytes = `656C` says = `bytes 1-2/5` )
                     ( range = `bytes=3-` status = 206 bytes = `6C6F` says = `bytes 3-4/5` )
                     ( range = `bytes=-1` status = 206 bytes = `6F` says = `bytes 4-4/5` )
                     ( range = `bytes=2-99` status = 206 bytes = `6C6C6F` says = `bytes 2-4/5` )
                     " several ranges, or nonsense: the whole
                     ( range = `bytes=0-1,3-4` status = 200 bytes = `68656C6C6F` )
                     ( range = `bytes=4-1` status = 200 bytes = `68656C6C6F` )
                     " last: a refusal rolls back the rows of the test
                     ( range = `bytes=5-` status = 416 says = `bytes */5` ) ).
    LOOP AT parts INTO DATA(part).
      DATA(adapter) = NEW zcl_axp_adapter_fake( method = `GET` path = `/projects/Files('UT_F6')/content`
                                                headers = VALUE #( ( name = `range` value = part-range ) ) ).
      zcl_axp_app=>create( setup = NEW lcl_setup( ) )->handle( adapter ).
      cl_abap_unit_assert=>assert_equals( exp = part-status act = adapter->status msg = part-range ).
      cl_abap_unit_assert=>assert_equals( exp = part-bytes act = adapter->response_binary msg = part-range ).
      DATA(says) = ``.
      LOOP AT adapter->response_headers INTO DATA(header) WHERE name CS `content-range`.
        says = header-value.
      ENDLOOP.
      cl_abap_unit_assert=>assert_equals( exp = part-says act = says msg = part-range ).
    ENDLOOP.
  ENDMETHOD.

  METHOD media_entity.
    DATA(blobs) = NEW zcl_axp_test_client( NEW lcl_blob_setup( ) ).
    " the body is the content; the number comes from the subobject, which is empty here
    DATA(created) = blobs->request( method = `POST` url = `/blobs/Docs` body = `hello`
                                    headers = VALUE #( ( name = `content-type` value = `text/plain` ) ) )->expect_status( 201 ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( created->body CS `"mimeType":"text/plain"` ) msg = created->body ).
    DATA(key) = match( val = created->body pcre = `(?<="fileId":")[^"]+` ).
    " the test client hands on text only
    DATA(adapter) = NEW zcl_axp_adapter_fake( method = `GET` path = |/blobs/Docs('{ key }')/$value| ).
    zcl_axp_app=>create( setup = NEW lcl_blob_setup( ) )->handle( adapter ).
    cl_abap_unit_assert=>assert_equals( exp = CONV xstring( `68656C6C6F` ) act = adapter->response_binary ).
    blobs->request( method = `PUT` url = |/blobs/Docs('{ key }')/$value| body = `bye`
                    headers = VALUE #( ( name = `content-type` value = `text/plain` ) ) )->expect_status( 204 ).
    adapter = NEW #( method = `GET` path = |/blobs/Docs('{ key }')/$value| ).
    zcl_axp_app=>create( setup = NEW lcl_blob_setup( ) )->handle( adapter ).
    cl_abap_unit_assert=>assert_equals( exp = CONV xstring( `627965` ) act = adapter->response_binary ).
    created = blobs->request( method = `POST` url = `/blobs/Docs` body = `{"fileName":"77","mimeType":"text/plain"}`
                              headers = VALUE #( ( name = `content-type` value = `application/json` ) ) )->expect_status( 201 ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( created->body CS `"fileId":"0000000977"` ) msg = created->body ).
    cl_abap_unit_assert=>assert_true( xsdbool( blobs->get( `/blobs/$metadata` )->body CS `<EntityType Name="Docs" HasStream="true">` ) ).
    " links to the content, for a client that asks for all control information
    DATA(full) = blobs->get( |/blobs/Docs('{ key }')?$format=application/json;odata.metadata=full| )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( full->body CS `"content@odata.mediaReadLink":"Docs('` ) msg = full->body ).
  ENDMETHOD.

  METHOD upload_stays_bytes.
    " the value of an upload: bytes for the writer, base64 only for who reads it as JSON
    DATA(value) = NEW zcl_acap_bytes( CONV #( `68656C6C6F` ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV xstring( `68656C6C6F` ) act = value->bytes ).
    DATA(body) = zcl_axp_json_tree=>object( ).
    body->set( name = `content` value = value ).
    cl_abap_unit_assert=>assert_equals( exp = `{"content":"aGVsbG8="}` act = body->stringify( ) ).
    TRY.
        cl_abap_unit_assert=>assert_equals( exp = `aGVsbG8=` act = body->get( `content` )->as_string( ) ).
      CATCH zcx_axp_http_error.
        cl_abap_unit_assert=>fail( ).
    ENDTRY.
    " bytes that are no text arrive unchanged, by POST and by PUT, and the first bytes are still checked
    DATA(setup) = NEW lcl_blob_setup( ).
    DATA(png) = CONV xstring( `89504E470D0A1A0A00FF80` ).
    DATA(posted) = NEW zcl_axp_adapter_fake( method = `POST` path = `/blobs/Pictures` bytes = png
                                             headers = VALUE #( ( name = `content-type` value = `image/png` )
                                                                ( name = `x-csrf-token` value = `valid` ) ) ).
    zcl_axp_app=>create( setup = setup )->handle( posted ).
    cl_abap_unit_assert=>assert_equals( exp = 201 act = posted->status msg = posted->response_text ).
    DATA(key) = match( val = posted->response_text pcre = `(?<="fileId":")[^"]+` ).
    SELECT SINGLE mimeType, content FROM zr_acapdemofile WHERE fileId = @key INTO @DATA(stored).
    cl_abap_unit_assert=>assert_equals( exp = png act = stored-content ).
    cl_abap_unit_assert=>assert_equals( exp = `image/png` act = |{ stored-mimetype }| ).
    " 20 bytes at most in this service (max_media_size), 12 for a picture (@Validation.Maximum)
    TYPES: BEGIN OF ty_try,
             method TYPE string,
             bytes  TYPE xstring,
             type   TYPE string,
             status TYPE i,
           END OF ty_try.
    DATA tries TYPE STANDARD TABLE OF ty_try WITH EMPTY KEY.
    DATA(long) = CONV xstring( `89504E470D0A1A0A0000000000` ).
    DATA(longer) = CONV xstring( `89504E470D0A1A0A000000000000000000000000000000` ).
    tries = VALUE #( ( method = `POST` bytes = long status = 413 ) ( method = `PUT` bytes = long status = 413 )
                     ( method = `POST` bytes = longer status = 413 ) ( method = `PUT` bytes = longer status = 413 )
                     ( method = `POST` bytes = `4D5A` status = 415 ) ( method = `PUT` bytes = `4D5A` status = 415 )
                     ( method = `POST` bytes = png type = `image/gif` status = 415 ) ( method = `PUT` bytes = png type = `image/gif` status = 415 ) ).
    LOOP AT tries INTO DATA(try).
      " a refusal rolls back the rows
      DATA files TYPE STANDARD TABLE OF zr_acapdemofile WITH EMPTY KEY.
      files = VALUE #( ( fileId = `UT_P1` mimeType = `image/png` ) ).
      zcl_acap_mock=>discard( ).
      zcl_acap_mock=>insert( table = `zr_acapdemofile` data = files ).
      DATA(adapter) = NEW zcl_axp_adapter_fake( method = try-method bytes = try-bytes
                                                path = COND #( WHEN try-method = `POST` THEN `/blobs/Pictures` ELSE `/blobs/Pictures('UT_P1')/$value` )
                                                headers = VALUE #( ( name = `x-csrf-token` value = `valid` )
                                                                   ( name  = `content-type`
                                                                     value = COND #( WHEN try-type IS INITIAL THEN `image/png` ELSE try-type ) ) ) ).
      zcl_axp_app=>create( setup = setup )->handle( adapter ).
      cl_abap_unit_assert=>assert_equals( exp = try-status act = adapter->status msg = |{ try-method } { try-bytes } { try-type }| ).
    ENDLOOP.
  ENDMETHOD.

  METHOD upload_is_checked.
    DATA files TYPE STANDARD TABLE OF zr_acapdemofile WITH EMPTY KEY.
    " content that was stored before the rule: its other fields can still change
    files = VALUE #( ( fileId = `UT_F4` mimeType = `application/x-old` content = `4D5A` ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemofile` data = files ).
    DATA(json) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `application/json` ) ( name = `if-match` value = `*` ) ).
    client( )->request( method = `PATCH` url = `/projects/Files('UT_F4')` headers = json body = `{"fileName":"old.bin"}` )->expect_status( 200 ).
    DATA(response) = client( )->get( `/projects/$metadata` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = response->body sub = `Term="Core.AcceptableMediaTypes"` ) >= 0 ) ).
    " each refusal rolls the mock rows back, so what follows does not rely on them
    " base64 in a POST: the bytes are those of a program, not of a PNG
    client( )->request( method = `POST` url = `/projects/Files` headers = json
                        body = `{"fileId":"UT_F5","mimeType":"image/png","content":"TVqQAA=="}` )->expect_status( 415 ).
    SELECT COUNT(*) FROM zr_acapdemofile WHERE fileId = 'UT_F5' INTO @DATA(created).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = created ).
    " raw PUT of a type that is not on the list
    zcl_acap_mock=>insert( table = `zr_acapdemofile` data = files ).
    client( )->request( method = `PUT` url = `/projects/Files('UT_F4')/content` body = `hello`
                        headers = VALUE #( ( name = `content-type` value = `text/html` ) ( name = `if-match` value = `*` ) )
                      )->expect_status( 415 ).
  ENDMETHOD.

  METHOD upsert_and_authorization.
    DATA(json) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `application/json` ) ).
    client( )->request( method = `PUT` url = `/projects/Memos('UT_M1')` body = `{"body":"new"}` headers = json )->expect_status( 201 ).
    client( )->request( method = `POST` url = `/projects/Tags` headers = json
                        body = `{"tagId":"99999999-9999-9999-9999-999999999999","tagText":"Test"}` )->expect_status( 201 ).
    " refused by the authority class; last, because a refusal rolls back the rows of the test
    client( )->request( method = `DELETE` url = `/projects/Tags(99999999-9999-9999-9999-999999999999)` )->expect_status( 403 ).
  ENDMETHOD.

  METHOD writes_through_navigation.
    client( )->request( method = `POST` url = `/projects/Projects('UT_P1')/Tasks`
                        body = `{"taskNo":"0002","title":"Second","effort":2}`
                        headers = VALUE #( ( name = `content-type` value = `application/json` ) ) )->expect_status( 201 ).
    SELECT COUNT(*) FROM zr_acapdemotask WHERE projectId = 'UT_P1' INTO @DATA(count).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = count ).
  ENDMETHOD.

ENDCLASS.
