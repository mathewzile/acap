CLASS zcl_acap_demo_service DEFINITION
  PUBLIC
  INHERITING FROM zcl_acap_service
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING reader  TYPE REF TO zif_acap_meta_reader OPTIONAL
                numbers TYPE REF TO zif_acap_numbers OPTIONAL
                jobs    TYPE REF TO zif_acap_async_store OPTIONAL.
    METHODS zif_acap_service~define REDEFINITION.

  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_acap_demo_service IMPLEMENTATION.

  METHOD constructor.
    super->constructor( reader ).
    me->numbers = numbers.
    " actions may be sent with Prefer: respond-async
    async = abap_true.
    async_store = jobs.
    " who may do what on the entities with @auth
    authority = NEW zcl_acap_demo_authority( ).
    " handlers: before the row is written, on create and on PATCH/PUT. A refusal rolls the request back.
    register( phase   = zif_acap_handler=>phase-before
              entity  = `Projects`
              event   = zif_acap_handler=>event-create
              handler = NEW zcl_acap_demo_project_handler( ) ).
    register( phase   = zif_acap_handler=>phase-before
              entity  = `Projects`
              event   = zif_acap_handler=>event-update
              handler = NEW zcl_acap_demo_project_handler( ) ).
    " the same table through ProjectNames: a handler sees the hidden columns too, so the duration stays right
    register( phase   = zif_acap_handler=>phase-before
              entity  = `ProjectNames`
              event   = zif_acap_handler=>event-update
              handler = NEW zcl_acap_demo_project_handler( ) ).
    register( phase   = zif_acap_handler=>phase-before
              entity  = `Tasks`
              event   = zif_acap_handler=>event-create
              handler = NEW zcl_acap_demo_task_handler( ) ).
    register( phase   = zif_acap_handler=>phase-before
              entity  = `Tasks`
              event   = zif_acap_handler=>event-update
              handler = NEW zcl_acap_demo_task_handler( ) ).
    " after read: fills the virtual property openTasks of Projects (one SELECT for all rows of a read)
    register( phase   = zif_acap_handler=>phase-after
              entity  = `Projects`
              event   = zif_acap_handler=>event-read
              handler = NEW zcl_acap_demo_virtuals( ) ).
    " actions and functions: an on handler; the event is the name of the operation (upper case)
    DATA(operations) = NEW zcl_acap_demo_operations( ).
    register( phase = zif_acap_handler=>phase-on entity = `Projects` event = `APPROVE` handler = operations ).
    register( phase = zif_acap_handler=>phase-on entity = `Projects` event = `OPENTASKS` handler = operations ).
    register( phase = zif_acap_handler=>phase-on entity = `Projects` event = `DAILYBUDGET` handler = operations ).
    register( phase = zif_acap_handler=>phase-on entity = `` event = `TOTALBUDGET` handler = operations ).
    register( phase = zif_acap_handler=>phase-on entity = `` event = `PLANEFFORT` handler = operations ).
  ENDMETHOD.


  METHOD zif_acap_service~define.
    " What is exposed: the table entities, their keys and compositions, and a few rules.
    " Annotations are those of CAP: of an entity or action above it, of a field to the right of the field. An
    " entity can be created, changed and deleted unless @readonly or @Capabilities say otherwise. A field of the
    " table is listed to annotate it, to give it an alias (as) or to say its capitals: the table only knows
    " capitals, so a property of two words has them when the field is listed. Keywords are case-free.
    result = VALUE #(
      ( `service Projects` )
      ( `` )
      ( `@title: 'Project' @description: 'A project with its tasks'` )
      ( `// what $search looks at` )
      ( `@cds.search: { name }` )
      ( `// other entities that point to a project offer the projects as value help` )
      ( `@cds.odata.valuelist` )
      ( `// the key as a user knows it` )
      ( `@Common.SemanticKey: [projectId]` )
      ( `// after a change of the dates a user interface reads the duration again` )
      ( `@Common.SideEffects #dates: { SourceProperties: [startDate, endDate], TargetProperties: ['durationDays'] }` )
      ( `// how a user interface shows a project: the terms of the UI vocabulary, as in CAP. They are part of` )
      ( `// $metadata; a mistake in them is an error of $metadata` )
      ( `@(UI: {` )
      ( `  HeaderInfo: { TypeName: 'Project', TypeNamePlural: 'Projects', Title: { Value: name }, Description: { Value: projectId } },` )
      ( `  SelectionFields: [ status, startDate ],` )
      ( `  LineItem: [` )
      ( `    { Value: projectId },` )
      ( `    { Value: name, ![@UI.Importance]: #High },` )
      ( `    { Value: status, Criticality: (status = 'A' ? 3 : status = 'R' ? 2 : 0) },` )
      ( `    { Value: startDate }, { Value: endDate }, { Value: budget }, { Value: openTasks },` )
      ( `    { $Type: 'UI.DataFieldForAction', Action: 'Projects.Approve', Label: 'Approve' }` )
      ( `  ],` )
      ( `  Identification: [ { $Type: 'UI.DataFieldForAction', Action: 'Projects.Approve', Label: 'Approve' } ],` )
      ( `  FieldGroup #Plan: { Data: [ { Value: status }, { Value: startDate }, { Value: endDate }, { Value: durationDays } ] },` )
      ( `  FieldGroup #Money: { Data: [ { Value: budget }, { Value: sponsor }, { Value: Details.costCenter, Label: 'Cost center' } ] },` )
      ( `  Facets: [` )
      ( `    { $Type: 'UI.CollectionFacet', ID: 'Project', Label: 'Project', Facets: [` )
      ( `      { $Type: 'UI.ReferenceFacet', Label: 'Plan', Target: '@UI.FieldGroup#Plan' },` )
      ( `      { $Type: 'UI.ReferenceFacet', Label: 'Money', Target: '@UI.FieldGroup#Money' } ] },` )
      ( `    { $Type: 'UI.ReferenceFacet', Label: 'Tasks', Target: 'Tasks/@UI.LineItem' }` )
      ( `  ]` )
      ( `})` )
      ( `// all fields of the table, and two of other entities. statusText comes over an association: read only.` )
      ( `// sponsor comes over a composition of one: POST and PATCH of a project write it to ProjectDetails` )
      ( `entity Projects as projection on ZR_ACAPDemoProject {` )
      ( `  *,` )
      ( `  Status.text as statusText,` )
      ( `  Details.sponsor` )
      ( `}` )
      ( `  key projectId  @title: 'Project ID'` )
      ( `  // the client must send these; also checked on PATCH` )
      ( `  name         @title: 'Project name' @mandatory` )
      ( `  startDate    @title: 'Start' @mandatory @Core.Immutable` )
      ( `  endDate      @title: 'End' @mandatory` )
      ( `  // a check over several fields, and over the tasks: after the write, before the commit` )
      ( `  budget       @title: 'Budget' @assert.range: [0, _] @assert: (case` )
      ( `                 when budget < 1000 and exists Tasks[effort > 100]` )
      ( `                 then 'The budget is too low for a task of more than 100 days' end)` )
      ( `  // set by the handler: the client cannot send them` )
      ( `  durationDays @title: 'Days' @readonly` )
      ( `  // the values the status can have; a user interface shows statusText in its place` )
      ( `  status       @title: 'Status' @readonly @Common.Text: statusText @assert.range enum {` )
      ( `                 New = 'N'; InReview = 'R'; Approved = 'A' }` )
      ( `  // filled by ACAP` )
      ( `  createdAt    @cds.on.insert: $now` )
      ( `  createdBy    @cds.on.insert: $user` )
      ( `  changedAt    @cds.on.insert: $now  @cds.on.update: $now  @odata.etag` )
      ( `  changedBy    @cds.on.insert: $user @cds.on.update: $user` )
      ( `  // not a column: the after read handler fills it; no $filter or $orderby on it` )
      ( `  virtual openTasks : Integer @title: 'Open tasks'` )
      ( `  // [] is to-many; without it a project has one entity of details, or none` )
      ( `  composition Tasks : Tasks[] on projectId = projectId` )
      ( `  composition Details : ProjectDetails on projectId = projectId` )
      ( `  association Status : Statuses on status = status` )
      ( `` )
      ( `entity ProjectDetails as projection on ZR_ACAPDemoProjectDetail` )
      ( `  key projectId` )
      ( `  sponsor    @title: 'Sponsor'` )
      ( `  costCenter @title: 'Cost center'` )
      ( `  approvedOn @title: 'Approved on'` )
      ( `` )
      ( `// a field over a to-many path: one row for each task, and one for a project without tasks. It is read` )
      ( `// only, and the key of the task belongs to its key` )
      ( `entity ProjectTasks as projection on ZR_ACAPDemoProject {` )
      ( `  key projectId,` )
      ( `  key Tasks.taskNo,` )
      ( `  name,` )
      ( `  Tasks.title,` )
      ( `  Tasks.effort as taskEffort` )
      ( `}` )
      ( `  association Tasks : Tasks[] on projectId = projectId` )
      ( `` )
      ( `// the statuses. localized: a read gives the text in the language of the client (Accept-Language) when` )
      ( `// texts has one, else the text of this entity` )
      ( `entity Statuses as projection on ZR_ACAPDemoStatus` )
      ( `  key status` )
      ( `  localized text` )
      ( `  composition texts : StatusTexts[] on status = status` )
      ( `` )
      ( `@cds.search: { title }` )
      ( `entity Tasks as projection on ZR_ACAPDemoTask` )
      ( `  key projectId, taskNo` )
      ( `  title  @mandatory` )
      ( `  effort @mandatory` )
      ( `  doneOn @readonly` )
      ( `  // to-one navigation, read only: Tasks(...)/Project, $expand=Project, $select=Project` )
      ( `  association Project : Projects on projectId = projectId` )
      ( `` )
      ( `// a UUID key: the client may leave it out, ACAP then generates it (as CAP does for cuid)` )
      ( `// protected: ZCL_ACAP_DEMO_AUTHORITY decides; it refuses delete, so DELETE Tags(...) is 403` )
      ( `@auth: { object: 'zacap_tags', area: 'demo' }` )
      ( `@cds.search: { tagText }` )
      ( `entity Tags as projection on ZR_ACAPDemoTag` )
      ( `  key tagId` )
      ( `  tagText @mandatory` )
      ( `` )
      ( `// the translations of the statuses: key = that of the status and locale; write them with POST StatusTexts` )
      ( `entity StatusTexts as projection on ZR_ACAPDemoStatusText` )
      ( `  key status, locale` )
      ( `  text @mandatory` )
      ( `` )
      ( `// the switches of the request log (application log object ZACAP): scope USER or ENDPOINT, value the user or` )
      ( `// the mount path (/projects), logLevel OFF, ERRORS, REFUSALS or ALL. Expose it only to administrators.` )
      ( `entity LogSwitches as projection on ZR_ACAPLogConfig` )
      ( `  key scope, value` )
      ( `  expiresAt` )
      ( `  // with @assert.range, a write of a value that the enum does not list is 400` )
      ( `  logLevel @mandatory @assert.range enum { Off = 'OFF'; Errors = 'ERRORS'; Refusals = 'REFUSALS'; All = 'ALL' }` )
      ( `` )
      ( `// a singleton: one entity, addressed by its name (GET and PATCH FirstMemo), the first row in key order` )
      ( `@odata.singleton` )
      ( `entity FirstMemo as projection on ZR_ACAPDemoMemo` )
      ( `  key memoId` )
      ( `` )
      ( `// a STRING column (body): shows how such a column behaves in $orderby=Tasks/$count (GROUP BY); the Tasks` )
      ( `// of a memo are those whose projectId equals the memoId (the same table as Tasks, read as MemoTasks)` )
      ( `// upsert: PUT or PATCH on a memo that does not exist creates it` )
      ( `@upsert` )
      ( `entity Memos as projection on ZR_ACAPDemoMemo` )
      ( `  key memoId` )
      ( `  composition MemoTasks : MemoTasks[] on memoId = projectId` )
      ( `` )
      ( `@readonly` )
      ( `entity MemoTasks as projection on ZR_ACAPDemoTask` )
      ( `  key projectId, taskNo` )
      ( `  doneOn` )
      ( `` )
      ( `// a CDS view entity: always with @readonly, the key is declared as for a table` )
      ( `@readonly` )
      ( `entity ProjectEffort as projection on ZI_ACAPDemoProjectEffort` )
      ( `  key projectId` )
      ( `  taskCount, effortSum` )
      ( `` )
      ( `// for an analytical table or a chart: what has a default aggregation is a measure, the other fields can be` )
      ( `// grouped. GET ProjectAnalysis?$apply=groupby((status,statusText),aggregate(budget,durationDays))` )
      ( `@Aggregation.ApplySupported` )
      ( `@readonly` )
      ( `@title: 'Project'` )
      ( `@cds.search: { name }` )
      ( `// a chart above the table, and the table grouped by status with the totals of the measures` )
      ( `@Analytics.AggregatedProperty #budgetSum: { Name: 'budgetSum', AggregationMethod: 'sum', AggregatableProperty: budget,` )
      ( `                                            ![@Common.Label]: 'Total budget' }` )
      ( `@UI.Chart: { Title: 'Budget by status', ChartType: #Column, Dimensions: [status], DynamicMeasures: ['@Analytics.AggregatedProperty#budgetSum'] }` )
      ( `@UI.PresentationVariant: { GroupBy: [status], Total: [budget, durationDays], Visualizations: ['@UI.Chart', '@UI.LineItem'] }` )
      ( `entity ProjectAnalysis as projection on ZR_ACAPDemoProject {` )
      ( `  projectId, name, startDate, endDate, status, budget, durationDays, createdBy,` )
      ( `  Status.text as statusText` )
      ( `}` )
      ( `  key projectId  @title: 'Project ID'` )
      ( `  name         @title: 'Project name'` )
      ( `  startDate    @title: 'Start'` )
      ( `  endDate      @title: 'End'` )
      ( `  status       @title: 'Status' @Common.Text: statusText` )
      ( `  budget       @title: 'Budget' @Aggregation.default: #SUM` )
      ( `  durationDays @title: 'Days' @Aggregation.default: #AVG` )
      ( `  createdBy    @title: 'Created by'` )
      ( `  association Status : Statuses on status = status` )
      ( `` )
      ( `// a tree: associations of an entity to itself, [] for the to-many direction` )
      ( `// GET Categories('ROOT')?$expand=Children($levels=max) and Categories('U13')?$expand=Parent($levels=3)` )
      ( `// parentId gets a value help: the association Parent leads to an entity with @cds.odata.valuelist` )
      ( `// with @hierarchy a tree table can show it: $apply with TopLevels, ancestors, descendants and traverse` )
      ( `@title: 'Category'` )
      ( `@hierarchy: Parent` )
      ( `@cds.search: { name }` )
      ( `@cds.odata.valuelist` )
      ( `entity Categories as projection on ZR_ACAPDemoCategory` )
      ( `  key categoryId @title: 'Category ID'` )
      ( `  name     @title: 'Name' @mandatory` )
      ( `  parentId @title: 'Parent category'` )
      ( `  // a parent that does not exist is refused` )
      ( `  association Parent : Categories on parentId = categoryId @assert.target @assert.target.message: 'This parent category does not exist'` )
      ( `  association Children : Categories[] on categoryId = parentId` )
      ( `` )
      ( `// a stream: PUT, GET and DELETE Files('F1')/content work with the raw bytes; the media type and the` )
      ( `// file name are ordinary fields. The content is not part of the JSON of a file` )
      ( `// with @odata.mediaStream the content is also at Files('F1')/$value` )
      ( `@odata.mediaStream: content` )
      ( `entity Files as projection on ZR_ACAPDemoFile` )
      ( `  key fileId` )
      ( `  fileName, mimeType` )
      ( `  changedAt @cds.on.insert: $now @cds.on.update: $now @odata.etag` )
      ( `  // what may be uploaded: the types, the size; the first bytes must be those of the declared type.` )
      ( `  // An annotation goes on in the next line while a bracket is open` )
      ( `  content   @(Core.MediaType: mimeType,` )
      ( `              Core.ContentDisposition.Filename: fileName,` )
      ( `              Core.AcceptableMediaTypes: ['text/plain', 'text/csv', 'application/pdf', 'image/png', 'image/jpeg'],` )
      ( `              Validation.Maximum: '10MB')` )
      ( `` )
      ( `// the key comes from the number range object ZACAP_DEMO, interval 01: the client does not send it` )
      ( `entity Tickets as projection on ZR_ACAPDemoTicket` )
      ( `  key ticketId @numberrange: ['ZACAP_DEMO', '01']` )
      ( `  title     @mandatory` )
      ( `  createdAt @cds.on.insert: $now` )
      ( `` )
      ( `// the same table with rows limited per user: GET MyProjects lists the projects you created, another one` )
      ( `// is not found, and PATCH on it is 403. $user is the name of the user that is logged on` )
      ( `@restrict: [{ grant: ['READ', 'UPDATE'], where: (createdBy = $user) }]` )
      ( `@Capabilities.InsertRestrictions.Insertable: false` )
      ( `@Capabilities.DeleteRestrictions.Deletable: false` )
      ( `entity MyProjects as projection on ZR_ACAPDemoProject` )
      ( `  key projectId` )
      ( `` )
      ( `// some fields of the table only: the others (budget, status, ...) are unknown to the client, and a PATCH` )
      ( `// or PUT keeps what they hold. Instead of the list, excluding { budget } leaves out what it names` )
      ( `@Capabilities.InsertRestrictions.Insertable: false` )
      ( `@Capabilities.DeleteRestrictions.Deletable: false` )
      ( `entity ProjectNames as projection on ZR_ACAPDemoProject {` )
      ( `  key projectId,` )
      ( `  name    @title: 'Name' @mandatory,` )
      ( `  endDate as finishedOn` )
      ( `}` )
      ( `  // hidden, and still filled on every change` )
      ( `  changedAt @cds.on.insert: $now  @cds.on.update: $now` )
      ( `  changedBy @cds.on.insert: $user @cds.on.update: $user` )
      ( `` )
      ( `// the rows of a condition only, and calculated fields: both are worked out by the database` )
      ( `@readonly` )
      ( `entity OpenProjects as projection on ZR_ACAPDemoProject {` )
      ( `  key projectId,` )
      ( `  name, budget, startDate, endDate,` )
      ( `  budget * 1.2 as budgetWithReserve : Decimal(15,2),` )
      ( `  case when budget >= 10000 then 'large' else 'small' end as size : String(5)` )
      ( `} where status <> 'A'` )
      ( `` )
      ( `// structured parameters and results: POST PlanEffort with {"tasks":[{"title":"a","effort":2.5}]}` )
      ( `type PlannedTask { title : String(60); effort : Decimal(9,2) }` )
      ( `type Plan { taskCount : Integer; effort : Decimal(9,2) }` )
      ( `action PlanEffort ( tasks : many PlannedTask @mandatory ) returns Plan` )
      ( `` )
      ( `// action: POST Projects('P1')/Approve with {"reason":"..."}; bound to one entity, answers with it.` )
      ( `// A user interface reads the status and its text again after it` )
      ( `@Common.SideEffects: { TargetProperties: ['status', 'statusText'] }` )
      ( `// a user interface asks before it runs the action` )
      ( `@Common.IsActionCritical` )
      ( `action Approve on Projects ( reason : String ) returns Projects` )
      ( `// function: GET Projects('P1')/OpenTasks()` )
      ( `function OpenTasks on Projects () returns Integer` )
      ( `// function with a parameter: GET Projects('P1')/DailyBudget(days=10)` )
      ( `function DailyBudget on Projects ( days : Integer ) returns Decimal` )
      ( `// unbound function: GET TotalBudget()` )
      ( `function TotalBudget () returns Decimal` ) ).
  ENDMETHOD.

ENDCLASS.
