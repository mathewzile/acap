@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP: logging switches'
define root table entity ZR_ACAPLogConfig
{
  // USER or ENDPOINT
  key scope  : abap.char(8);
  // the user name, or the path of the endpoint as mounted (/projects)
  key value  : abap.char(60);
  // OFF, ERRORS, REFUSALS or ALL
  logLevel   : abap.char(8);
  // the switch is ignored after this time; initial for no end
  expiresAt  : abap.utclong;
}
