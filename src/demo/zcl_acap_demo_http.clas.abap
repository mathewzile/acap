CLASS zcl_acap_demo_http DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES if_http_service_extension.
ENDCLASS.



CLASS zcl_acap_demo_http IMPLEMENTATION.

  METHOD if_http_service_extension~handle_request.
    " the handler class of the HTTP service ZACAP_DEMO_HTTP
    zcl_axp_cloud=>serve( setup    = NEW zcl_acap_demo_routes( )
                          request  = request
                          response = response
                          dev_mode = abap_true ).
  ENDMETHOD.

ENDCLASS.
