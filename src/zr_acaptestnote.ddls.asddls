@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP unit tests only: item notes'
define table entity ZR_ACAPTestNote
{
  key orderId : abap.char(10);
  key itemNo  : abap.numc(4);
  key noteNo  : abap.numc(2);
  noteText    : abap.char(60);
  _item       : association to parent ZR_ACAPTestItem
                  on _item.orderId = $projection.orderId
                 and _item.itemNo  = $projection.itemNo;
}
