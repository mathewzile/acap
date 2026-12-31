@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP unit tests: a table with a STRING column'
define root table entity ZR_ACAPTestMemo
{
  key memoId : abap.char(10);
  body       : abap.string(0) null;
  // a flag (abap_boolean) is an OData Boolean
  pinned     : abap_boolean;
}
