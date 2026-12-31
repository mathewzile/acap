@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: tags with a UUID key'
define root table entity ZR_ACAPDemoTag
{
  key tagId : abap.raw(16);
  tagText   : abap.char(40);
}
