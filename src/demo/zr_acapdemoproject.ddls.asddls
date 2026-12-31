@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: projects'
define root table entity ZR_ACAPDemoProject
{
  key projectId : abap.char(10);
  name          : abap.char(60);
  startDate     : abap.datn;
  endDate       : abap.datn;
  budget        : abap.dec(15,2);
  status        : abap.char(1);
  durationDays  : abap.int4;
  createdAt     : abap.utclong;
  createdBy     : abap.char(12);
  changedAt     : abap.utclong;
  changedBy     : abap.char(12);
  _tasks        : composition of many ZR_ACAPDemoTask;
}
