@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP unit tests only: one field of each type'
define root table entity ZR_ACAPTestTypes
{
  key id  : abap.char(10);
  name    : abap.char(20);
  born    : abap.datn;
  alarm   : abap.timn;
  countI  : abap.int4;
  big     : abap.int8;
  amount  : abap.dec(11,3);
  ratio   : abap.fltp;
  stamp   : abap.utclong;
  uuid    : abap.raw(16);
}
