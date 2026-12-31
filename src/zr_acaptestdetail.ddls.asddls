@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP unit tests: details of an order, one row each'
define root table entity ZR_ACAPTestDetail
{
  key orderId : abap.char(10);
  carrier     : abap.char(40);
  weight      : abap.int4;
  shipOn      : abap.datn;
}
