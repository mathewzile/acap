@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: details of a project, one row each'
define root table entity ZR_ACAPDemoProjectDetail
{
  key projectId : abap.char(10);
  sponsor       : abap.char(60);
  costCenter    : abap.char(10);
  approvedOn    : abap.datn;
}
