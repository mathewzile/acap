CLASS zcl_acap_demo_routes DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_app_setup.
ENDCLASS.



CLASS zcl_acap_demo_routes IMPLEMENTATION.

  METHOD zif_axp_app_setup~setup.
    app->use( zcl_axp_mw=>request_id( ) ).
    app->use( zcl_axp_mw=>logger( ) ).
    app->use( zcl_axp_mw=>gzip( ) ).
    " the default of 1 MB is too small for uploads; 10 MB is also what ACAP allows for one stream (max_media_size)
    app->use( zcl_axp_mw=>body_limit( 10485760 ) ).

    " ACAP services: every POST, PATCH, PUT and DELETE needs a CSRF token (AXP default)
    DATA(projects) = NEW zcl_acap_demo_service( ).
    app->subtree( path = `/projects` handler = projects ).
    " the same projects with drafts
    DATA(drafts) = NEW zcl_acap_demo_draft_service( ).
    app->subtree( path = `/draft-projects` handler = drafts ).
    " Fiori elements preview of the entities of both: open /preview in a browser. * is every system, productive ones too:
    " for this demo only. In your own service list the IDs of your development systems: systems = VALUE #( ( `DEV` ) )
    app->subtree( path    = `/preview`
                  handler = NEW zcl_acap_preview( systems = VALUE #( ( zcl_acap_preview=>every_system ) )
                                                  )->add( path = `/projects` service = projects
                                                  )->add( path = `/draft-projects` service = drafts ) ).
    " puts the projects demo back to its show data (GET): deletes what is in it
    app->get( path = `/projects-seed` handler = NEW zcl_acap_demo_seed( ) ).
  ENDMETHOD.

ENDCLASS.
