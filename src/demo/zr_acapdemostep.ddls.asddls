@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: steps of a project, a tree'
define root table entity ZR_ACAPDemoStep
{
  key stepId   : abap.raw(16);
  projectId    : abap.char(10);
  parentStepId : abap.raw(16);
  title        : abap.char(60);
  _parentStep  : association of many to one ZR_ACAPDemoStep on _parentStep.stepId = $projection.parentStepId;
}
