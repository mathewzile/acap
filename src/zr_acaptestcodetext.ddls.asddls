@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP unit tests: translated texts of the codes'
define root table entity ZR_ACAPTestCodeText
{
  key codeId : abap.char(40);
  key locale : abap.char(5);
  text       : abap.char(40);
}
