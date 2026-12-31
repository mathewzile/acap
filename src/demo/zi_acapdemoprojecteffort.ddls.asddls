@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'ACAP demo: effort per project (view entity)'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_ACAPDemoProjectEffort
  as select from ZR_ACAPDemoTask
{
  key projectId,
      count( * )    as taskCount,
      sum( effort ) as effortSum
}
group by
  projectId
