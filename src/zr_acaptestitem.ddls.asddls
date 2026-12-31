@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP unit tests only: order items'
define table entity ZR_ACAPTestItem
{
  key orderId : abap.char(10);
  key itemNo  : abap.numc(4);
  product     : abap.char(40);
  quantity    : abap.int4;
  price       : abap.dec(11,2);
  _notes      : composition of many ZR_ACAPTestNote;
  _order      : association to parent ZR_ACAPTestOrder
                  on _order.orderId = $projection.orderId;
}
