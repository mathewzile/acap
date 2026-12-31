# ACAP

ACAP (ABAP CAP) serves CDS table entities as OData V4 services in ABAP Cloud. You declare a service in the style of [SAP CAP](https://cap.cloud.sap), and add handlers only for your own rules.

```abap
CLASS zcl_shop_service DEFINITION PUBLIC INHERITING FROM zcl_acap_service CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS zif_acap_service~define REDEFINITION.
ENDCLASS.

CLASS zcl_shop_service IMPLEMENTATION.
  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service Shop` )
      ( `entity Orders as projection on zshop_order` )
      ( `  key orderId` )
      ( `  customer  @mandatory` )
      ( `  changedAt @cds.on.insert: $now @cds.on.update: $now @odata.etag` )
      ( `  composition Items : Items[] on orderId = orderId` )
      ( `entity Items as projection on zshop_item` )
      ( `  key orderId, itemNo` ) ).
  ENDMETHOD.
ENDCLASS.
```

This gives you create, read, update and delete, deep inserts, `$filter`, `$expand`, `$apply`, `$batch` and `$metadata`. Press **F9** in the class to check the declaration in ADT.

Also included: drafts, value helps, `@UI` annotations with a Fiori elements preview, tree and analytical tables, file uploads, actions and functions, and authorization with `@requires` and `@restrict`.

**As in CAP, a service is open unless you restrict it:** without `@requires`, `@restrict` or `@auth`, every user who can call the HTTP service can read and change its data.

## Requirements

- ABAP for Cloud Development with CDS table entities; only released SAP APIs are used
- [AXP](https://github.com/mathewzile/axp)
- Tested on SAP S/4HANA on premise, not yet on SAP BTP

## Install

1. Install AXP.
2. Pull this repository with [abapGit](https://abapgit.org) into the package `ZACAP`. Keep AXP, ACAP and your services in the same software component ([why](docs/guide.md#5-installing-it-and-the-public-api)).
3. Create an HTTP Service in ADT, and mount your class in its AXP routes:

```abap
app->subtree( path = `/shop` handler = NEW zcl_shop_service( ) ).
```

The demo in `ZACAP_DEMO` is optional and not meant for production: any user can reset its data and change the request log settings.

## Documentation

- [User guide](docs/guide.md)
- [Feature matrix](docs/feature-matrix.md): what is supported of OData, and the limits
- [Demo](docs/demo.md) and its [requests](docs/showcase.http)
- [Roadmap](docs/roadmap.md)
- [Design](docs/design.md), for contributors

## License

[MIT](LICENSE)
