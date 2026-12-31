@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP: asynchronous requests'
define root table entity ZR_ACAPAsyncRequest
{
  key jobId : abap.char(32);
  jobOwner  : abap.char(12);
  jobState  : abap.char(1);
  createdOn : abap.datn;
  // the request and the answer as XML
  content   : abap.rawstring(0) null;
}
