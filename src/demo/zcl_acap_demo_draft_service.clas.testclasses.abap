CLASS lcl_app DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
    INTERFACES zif_axp_transaction.
    INTERFACES zif_acap_numbers.
ENDCLASS.

CLASS lcl_app IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/d` handler = NEW zcl_acap_demo_draft_service( numbers = me ) ).
  ENDMETHOD.
  METHOD zif_axp_transaction~rollback.
    RETURN.
  ENDMETHOD.
  METHOD zif_acap_numbers~next.
    result = `987654321`.
  ENDMETHOD.
ENDCLASS.


"! A file with a draft: the content stays in the active entity until another one is uploaded
CLASS ltc_stream DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    CONSTANTS active TYPE string VALUE `/d/Files(fileId='UT_1',IsActiveEntity=true)`.
    CONSTANTS draft TYPE string VALUE `/d/Files(fileId='UT_1',IsActiveEntity=false)`.
    DATA bytes TYPE xstring.
    METHODS setup.
    METHODS teardown.
    METHODS keep_and_replace FOR TESTING.
    METHODS remove FOR TESTING.
    METHODS new_file FOR TESTING.
    METHODS refused FOR TESTING.
    "! What a tree table sends to create a node below another one, and to move it
    METHODS parent_by_reference FOR TESTING.
    METHODS tree_in_the_draft FOR TESTING.
    METHODS call
      IMPORTING method        TYPE string DEFAULT `POST`
                url           TYPE string
                body          TYPE string DEFAULT `{}`
                type          TYPE string DEFAULT `application/json`
      RETURNING VALUE(result) TYPE REF TO zcl_axp_test_response.
    METHODS stored
      RETURNING VALUE(result) TYPE string.
    METHODS shown
      IMPORTING url           TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.

CLASS ltc_stream IMPLEMENTATION.

  METHOD setup.
    DATA files TYPE STANDARD TABLE OF zr_acapdemofile WITH EMPTY KEY.
    files = VALUE #( ( fileId = 'UT_1' fileName = 'a.txt' mimeType = 'text/plain' changedAt = utclong_current( )
                       content = cl_abap_conv_codepage=>create_out( )->convert( `old` ) ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemofile` data = files ).
  ENDMETHOD.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

  METHOD call.
    DATA(app) = NEW lcl_app( ).
    DATA(headers) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = type ) ( name = `x-csrf-token` value = `valid` ) ).
    IF method <> `GET`.
      INSERT VALUE #( name = `if-match` value = `*` ) INTO TABLE headers.
    ENDIF.
    " the adapter itself, as the test client gives no binary answer
    DATA(adapter) = NEW zcl_axp_adapter_fake( method  = method
                                              path    = url
                                              headers = headers
                                              body    = COND #( WHEN method = `GET` OR method = `DELETE` THEN `` ELSE body ) ).
    zcl_axp_app=>create( setup = app transaction = app )->handle( adapter ).
    bytes = adapter->response_binary.
    result = NEW #( status = adapter->status body = adapter->response_text headers = adapter->response_headers ).
  ENDMETHOD.

  METHOD stored.
    SELECT SINGLE content FROM zr_acapdemofile WHERE fileId = 'UT_1' INTO @DATA(content).
    result = cl_abap_conv_codepage=>create_in( )->convert( content ).
  ENDMETHOD.

  METHOD shown.
    call( method = `GET` url = url && `/content` )->expect_status( 200 ).
    result = cl_abap_conv_codepage=>create_in( )->convert( bytes ).
  ENDMETHOD.

  METHOD keep_and_replace.
    call( url = active && `/DraftProjects.draftEdit` )->expect_status( 201 ).
    cl_abap_unit_assert=>assert_equals( act = shown( draft ) exp = `old` ).
    " the content was not copied, and another change does not lose it
    SELECT SINGLE content FROM zacap_dmo_file_d WHERE fileid = 'UT_1' INTO @DATA(copied).
    cl_abap_unit_assert=>assert_initial( copied ).
    call( method = `PATCH` url = draft body = `{"fileName":"b.txt"}` )->expect_status( 200 ).
    call( url = draft && `/DraftProjects.draftActivate` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_equals( act = stored( ) exp = `old` ).
    " a new one is in the draft only, until it is saved
    call( url = active && `/DraftProjects.draftEdit` )->expect_status( 201 ).
    call( method = `PUT` url = draft && `/content` body = `new` type = `text/csv` )->expect_status( 204 ).
    cl_abap_unit_assert=>assert_equals( act = shown( draft ) exp = `new` ).
    cl_abap_unit_assert=>assert_equals( act = shown( active ) exp = `old` ).
    call( url = draft && `/DraftProjects.draftActivate` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_equals( act = stored( ) exp = `new` ).
  ENDMETHOD.

  METHOD remove.
    call( url = active && `/DraftProjects.draftEdit` )->expect_status( 201 ).
    call( method = `DELETE` url = draft && `/content` )->expect_status( 204 ).
    call( method = `GET` url = draft && `/content` )->expect_status( 204 ).
    cl_abap_unit_assert=>assert_equals( act = shown( active ) exp = `old` ).
    call( url = draft && `/DraftProjects.draftActivate` )->expect_status( 200 ).
    cl_abap_unit_assert=>assert_initial( stored( ) ).
  ENDMETHOD.

  METHOD new_file.
    call( url = `/d/Files` body = `{"fileId":"UT_2"}` )->expect_status( 201 ).
    DATA(file) = `/d/Files(fileId='UT_2',IsActiveEntity=false)`.
    call( method = `GET` url = file && `/content` )->expect_status( 204 ).
    call( method = `PUT` url = file && `/content` body = `two` type = `text/plain` )->expect_status( 204 ).
    call( url = file && `/DraftProjects.draftActivate` )->expect_status( 201 ).
    cl_abap_unit_assert=>assert_equals( act = shown( `/d/Files('UT_2')` ) exp = `two` ).
  ENDMETHOD.

  METHOD parent_by_reference.
    DATA nodes TYPE STANDARD TABLE OF zr_acapdemocategory WITH EMPTY KEY.
    nodes = VALUE #( ( categoryId = 'UT_A' name = 'A' ) ( categoryId = 'UT_B' name = 'B' ) ).
    zcl_acap_mock=>insert( table = `zr_acapdemocategory` data = nodes ).
    call( url = `/d/Categories` body = `{"categoryId":"UT_C","name":"C","Parent@odata.bind":"Categories(categoryId='UT_A',IsActiveEntity=true)"}`
      )->expect_status( 201 ).
    SELECT SINGLE parentid FROM zacap_dmo_catg_d WHERE categoryid = 'UT_C' INTO @DATA(parent).
    cl_abap_unit_assert=>assert_equals( act = parent exp = 'UT_A' ).
    call( method = `PATCH` url = `/d/Categories(categoryId='UT_C',IsActiveEntity=false)`
          body = `{"Parent@odata.bind":"Categories(IsActiveEntity=true,categoryId='UT_B')"}` )->expect_status( 200 ).
    call( url = `/d/Categories(categoryId='UT_C',IsActiveEntity=false)/DraftProjects.draftActivate` )->expect_status( 201 ).
    SELECT SINGLE parentId FROM zr_acapdemocategory WHERE categoryId = 'UT_C' INTO @parent.
    cl_abap_unit_assert=>assert_equals( act = parent exp = 'UT_B' ).
  ENDMETHOD.

  METHOD tree_in_the_draft.
    " what a tree table in an object page sends: parents are drafts, new ones too
    CONSTANTS root TYPE string VALUE `/d/Projects(projectId='UT_P',IsActiveEntity=false)`.
    call( url = `/d/Projects` body = `{"projectId":"UT_P","name":"P","startDate":"2027-01-01","endDate":"2027-01-02","budget":1}` )->expect_status( 201 ).
    call( url = root && `/Steps` body = `{"stepId":"0a000000-0000-0000-0000-000000000001","title":"One"}` )->expect_status( 201 ).
    call( url = root && `/Steps`
          body = `{"title":"Two","ParentStep@odata.bind":"../Steps(stepId=0a000000-0000-0000-0000-000000000001,IsActiveEntity=false)"}` )->expect_status( 201 ).
    " there is a draft with that key, but no active entity
    call( url = root && `/Steps`
          body = `{"title":"No","ParentStep@odata.bind":"../Steps(stepId=0a000000-0000-0000-0000-000000000001,IsActiveEntity=true)"}` )->expect_status( 400 ).
    " the draft of another user
    INSERT zacap_dmo_step_d FROM @( VALUE #( stepid = '0A000000000000000000000000000009' projectid = 'UT_Q' draftuuid = 'FF09' ) ).
    INSERT zacap_draft_adm FROM @( VALUE #( draftuuid = 'FF09' root_table = 'ZACAP_DMO_PROJ_D' created_by = 'SOMEONE' ) ).
    call( url = root && `/Steps`
          body = `{"title":"No","ParentStep@odata.bind":"../Steps(stepId=0a000000-0000-0000-0000-000000000009,IsActiveEntity=false)"}` )->expect_status( 400 ).
    call( url = root && `/DraftProjects.draftActivate` )->expect_status( 201 ).
    SELECT title, parentStepId FROM zr_acapdemostep WHERE projectId = 'UT_P' ORDER BY title INTO TABLE @DATA(steps).
    cl_abap_unit_assert=>assert_equals( act = lines( steps ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = steps[ 2 ]-parentStepId exp = '0A000000000000000000000000000001' ).
  ENDMETHOD.

  METHOD refused.
    call( url = active && `/DraftProjects.draftEdit` )->expect_status( 201 ).
    call( method = `PUT` url = draft && `/content` body = `<a/>` type = `text/html` )->expect_status( 415 ).
    cl_abap_unit_assert=>assert_equals( act = shown( draft ) exp = `old` ).
  ENDMETHOD.

ENDCLASS.


CLASS ltc_declaration DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS builds FOR TESTING RAISING cx_static_check.
ENDCLASS.

CLASS ltc_declaration IMPLEMENTATION.

  METHOD builds.
    DATA(model) = NEW zcl_acap_demo_draft_service( )->get_model( ).
    cl_abap_unit_assert=>assert_equals( act = model-entities[ name = `Tasks` ]-draft-root exp = `Projects` ).
    cl_abap_unit_assert=>assert_char_cp( act = zcl_acap_csdl=>metadata( model ) exp = `*Common.DraftRoot*` ).
  ENDMETHOD.

ENDCLASS.
