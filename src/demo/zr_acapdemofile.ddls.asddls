@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: files with a stream property'
define root table entity ZR_ACAPDemoFile
{
  key fileId : abap.char(10);
  fileName   : abap.char(255);
  mimeType   : abap.char(128);
  content    : abap.rawstring(0) null;
  changedAt  : abap.utclong;
}
