@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: tasks of a project'
define table entity ZR_ACAPDemoTask
{
  key projectId : abap.char(10);
  key taskNo    : abap.numc(4);
  title         : abap.char(60);
  effort        : abap.dec(7,2);
  done          : abap.char(1);
  doneOn        : abap.datn;
  _project      : association to parent ZR_ACAPDemoProject
                    on _project.projectId = $projection.projectId;
}
