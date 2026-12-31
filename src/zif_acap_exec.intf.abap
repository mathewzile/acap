"! One OData request as data: what a service runs for a request of its own and for each part of $batch
INTERFACE zif_acap_exec
  PUBLIC .

  TYPES:
    BEGIN OF ty_header,
      name  TYPE string,
      value TYPE string,
    END OF ty_header,
    ty_headers TYPE STANDARD TABLE OF ty_header WITH EMPTY KEY,

    BEGIN OF ty_call,
      method   TYPE string,
      "! below the service root, starting with /, percent-encoded as sent
      path     TYPE string,
      "! the raw query string without the ?
      query    TYPE string,
      "! where the service is mounted, for Location
      base_url TYPE string,
      headers  TYPE ty_headers,
      body     TYPE string,
      "! An HTTP request of its own, not a part of $batch: the body is still in the request (text or bytes,
      "! read when the resource is known), and raw bytes can be answered
      direct   TYPE abap_bool,
      "! A part of a JSON batch: raw bytes can be sent (bytes) and answered (data), as base64url
      binary   TYPE abap_bool,
      bytes    TYPE xstring,
      "! The JSON body when it is there as data; body is then empty
      content  TYPE REF TO zif_axp_json_node,
    END OF ty_call,

    BEGIN OF ty_reply,
      status  TYPE i,
      headers TYPE ty_headers,
      body    TYPE string,
      "! Raw bytes, instead of body
      data    TYPE xstring,
    END OF ty_reply.

  "! Runs the call. An error comes as zcx_axp_http_error; nothing is committed here.
  "! request: the HTTP request the call arrived in (for handlers)
  METHODS execute
    IMPORTING call          TYPE ty_call
              request       TYPE REF TO zif_axp_request
    RETURNING VALUE(result) TYPE ty_reply
    RAISING   zcx_axp_http_error.

ENDINTERFACE.
