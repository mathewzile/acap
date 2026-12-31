@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP unit tests only: orders'
define root table entity ZR_ACAPTestOrder
{
  key orderId : abap.char(10);
  customer    : abap.char(40);
  total       : abap.dec(15,2);
  createdAt   : abap.utclong;
  changedAt   : abap.utclong;
  createdBy   : abap.char(12);
  changedBy   : abap.char(12);
  _items      : composition of many ZR_ACAPTestItem;
  _parent     : association of many to one ZR_ACAPTestOrder on _parent.orderId = $projection.customer;
}
