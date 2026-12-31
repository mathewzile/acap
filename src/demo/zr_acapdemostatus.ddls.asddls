@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: project statuses'
define root table entity ZR_ACAPDemoStatus
{
  key status : abap.char(1);
  text       : abap.char(40);
}
