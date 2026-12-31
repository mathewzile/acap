@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: a tree of categories'
define root table entity ZR_ACAPDemoCategory
{
  key categoryId : abap.char(10);
  parentId       : abap.char(10);
  name           : abap.char(40);
  _parent        : association of many to one ZR_ACAPDemoCategory on _parent.categoryId = $projection.parentId;
}
