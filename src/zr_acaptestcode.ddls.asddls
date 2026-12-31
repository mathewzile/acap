@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP unit tests: codes with a default text'
define root table entity ZR_ACAPTestCode
{
  key codeId : abap.char(40);
  text       : abap.char(40);
}
