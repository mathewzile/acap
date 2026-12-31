@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP unit tests: a tree with UUIDs and numbers'
define root table entity ZR_ACAPTestTree
{
  key id    : abap.raw(16);
  parent_id : abap.raw(16);
  nodeNo    : abap.int8;
  upNo      : abap.int8;
  _parent   : association of many to one ZR_ACAPTestTree on _parent.id = $projection.parent_id;
  _above    : association of many to one ZR_ACAPTestTree on _above.nodeNo = $projection.upNo;
}
