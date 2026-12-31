@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: texts of the project status'
define root table entity ZR_ACAPDemoStatusText
{
  key status : abap.char(1);
  key locale : abap.char(5);
  text       : abap.char(40);
}
