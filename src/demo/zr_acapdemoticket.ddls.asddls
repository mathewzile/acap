@ClientHandling.type: #CLIENT_DEPENDENT
@AbapCatalog.deliveryClass: #APPLICATION_DATA
@AccessControl.authorizationCheck: #NOT_ALLOWED
@EndUserText.label: 'ACAP demo: tickets with a number range key'
define root table entity ZR_ACAPDemoTicket
{
  key ticketId : abap.char(12);
  title        : abap.char(60);
  createdAt    : abap.utclong;
}
