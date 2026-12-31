CLASS lcl_app DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.

CLASS lcl_app IMPLEMENTATION.
  METHOD zif_axp_app_setup~setup.
    app->subtree( path = `/s` handler = NEW zcl_acap_demo_draft_service( ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_handler DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS computed_in_the_draft FOR TESTING.
    METHODS teardown.
ENDCLASS.

CLASS ltc_handler IMPLEMENTATION.

  METHOD computed_in_the_draft.
    DATA(json) = VALUE zif_axp_adapter=>ty_fields( ( name = `content-type` value = `application/json` ) ).
    DATA(client) = NEW zcl_axp_test_client( NEW lcl_app( ) ).
    client->request( method = `POST` url = `/s/Projects` headers = json
                     body = `{"projectId":"UT_DRAFT","startDate":"2027-01-01","endDate":"2027-01-11"}` )->expect_status( 201 ).
    DATA(draft) = `/s/Projects(projectId='UT_DRAFT',IsActiveEntity=false)`.
    DO 2 TIMES.
      DATA(task) = client->request( method = `POST` url = draft && `/Tasks` headers = json body = `{}` )->expect_status( 201 ).
    ENDDO.
    cl_abap_unit_assert=>assert_char_cp( act = task->body exp = `*"taskNo":"0002"*` ).
    cl_abap_unit_assert=>assert_char_cp( act = client->get( draft )->body exp = `*"durationDays":10*"openTasks":2*` ).
  ENDMETHOD.

  METHOD teardown.
    zcl_acap_mock=>discard( ).
  ENDMETHOD.

ENDCLASS.
