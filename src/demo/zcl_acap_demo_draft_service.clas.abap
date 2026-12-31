"! The projects demo with drafts: a user interface stores every change at once in the draft tables, and the
"! project itself changes when the draft is made active. The table entities are those of ZCL_ACAP_DEMO_SERVICE
CLASS zcl_acap_demo_draft_service DEFINITION
  PUBLIC
  INHERITING FROM zcl_acap_service
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING reader  TYPE REF TO zif_acap_meta_reader OPTIONAL
                numbers TYPE REF TO zif_acap_numbers OPTIONAL.
    METHODS zif_acap_service~define REDEFINITION.

  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_acap_demo_draft_service IMPLEMENTATION.

  METHOD constructor.
    super->constructor( reader ).
    me->numbers = numbers.
    " active entities: the same handlers as without drafts. SAVE is create and update
    DATA(project) = NEW zcl_acap_demo_project_handler( ).
    register( phase = zif_acap_handler=>phase-before entity = `Projects` event = zif_acap_handler=>event-save handler = project ).
    DATA(task) = NEW zcl_acap_demo_task_handler( ).
    register( phase = zif_acap_handler=>phase-before entity = `Tasks` event = zif_acap_handler=>event-save handler = task ).
    register( phase = zif_acap_handler=>phase-after entity = `Projects` event = zif_acap_handler=>event-read
              handler = NEW zcl_acap_demo_virtuals( ) ).
    " drafts: <Entity>.drafts
    DATA(draft) = NEW zcl_acap_demo_draft_handler( ).
    register( phase = zif_acap_handler=>phase-before entity = `Projects.drafts` event = zif_acap_handler=>event-new handler = draft ).
    register( phase = zif_acap_handler=>phase-before entity = `Projects.drafts` event = zif_acap_handler=>event-patch handler = draft ).
    register( phase = zif_acap_handler=>phase-after entity = `Projects.drafts` event = zif_acap_handler=>event-read handler = draft ).
    register( phase = zif_acap_handler=>phase-before entity = `Tasks.drafts` event = zif_acap_handler=>event-new handler = draft ).
  ENDMETHOD.


  METHOD zif_acap_service~define.
    result = VALUE #(
      ( `service DraftProjects` )
      ( `` )
      ( `// the root of the composition tree is draft-enabled; every entity of the tree names the table of its drafts` )
      ( `@odata.draft.enabled` )
      ( `@odata.draft.table: zacap_dmo_proj_d` )
      ( `@title: 'Project'` )
      ( `@cds.search: { name }` )
      ( `// a user interface that shows the draft reads the days again when a date was changed` )
      ( `@Common.SideEffects #dates: { SourceProperties: [startDate, endDate], TargetProperties: ['durationDays'] }` )
      ( `entity Projects as projection on ZR_ACAPDemoProject {` )
      ( `  *,` )
      ( `  Status.text as statusText,` )
      ( `  Details.sponsor` )
      ( `}` )
      ( `  key projectId  @title: 'Project ID'` )
      ( `  // checked when the draft is made active; until then a missing value is a message of the draft` )
      ( `  name         @title: 'Project name' @mandatory` )
      ( `  startDate    @title: 'Start' @mandatory` )
      ( `  // a draft stores such dates, and the user interface shows the message at the field` )
      ( `  endDate      @title: 'End' @mandatory @assert: (case` )
      ( `                 when endDate < startDate then 'The end date is before the start date' end)` )
      ( `  budget       @title: 'Budget' @assert.range: [0, _]` )
      ( `  durationDays @title: 'Days' @readonly` )
      ( `  status       @title: 'Status' @readonly @Common.Text: statusText` )
      ( `  createdAt    @title: 'Created on' @cds.on.insert: $now` )
      ( `  createdBy    @title: 'Created by' @cds.on.insert: $user` )
      ( `  changedAt    @title: 'Changed on' @cds.on.insert: $now  @cds.on.update: $now  @odata.etag` )
      ( `  changedBy    @title: 'Changed by' @cds.on.insert: $user @cds.on.update: $user` )
      ( `  virtual openTasks : Integer @title: 'Open tasks'` )
      ( `  composition Tasks : Tasks[] on projectId = projectId` )
      ( `  composition Steps : Steps[] on projectId = projectId` )
      ( `  composition Details : ProjectDetails on projectId = projectId` )
      ( `  association Status : Statuses on status = status` )
      ( `` )
      ( `@odata.draft.table: zacap_dmo_task_d` )
      ( `@title: 'Task'` )
      ( `entity Tasks as projection on ZR_ACAPDemoTask` )
      ( `  key projectId, taskNo` )
      ( `  // read only: a handler for Tasks.drafts gives a new task its number` )
      ( `  taskNo @title: 'No.' @readonly` )
      ( `  title  @title: 'Title' @mandatory` )
      ( `  effort @title: 'Effort' @mandatory` )
      ( `  done   @title: 'Done'` )
      ( `  doneOn @title: 'Done on' @readonly` )
      ( `  association Project : Projects on projectId = projectId` )
      ( `` )
      ( `// a tree below the project: a tree table in the object page shows and changes the drafts of the steps` )
      ( `@odata.draft.table: zacap_dmo_step_d` )
      ( `@title: 'Step'` )
      ( `@hierarchy: ParentStep` )
      ( `entity Steps as projection on ZR_ACAPDemoStep` )
      ( `  key stepId` )
      ( `  title        @title: 'Title' @mandatory` )
      ( `  projectId, parentStepId` )
      ( `  association ParentStep : Steps on parentStepId = stepId` )
      ( `` )
      ( `@odata.draft.table: zacap_dmo_detl_d` )
      ( `@title: 'Details'` )
      ( `entity ProjectDetails as projection on ZR_ACAPDemoProjectDetail` )
      ( `  key projectId` )
      ( `  sponsor    @title: 'Sponsor'` )
      ( `  costCenter @title: 'Cost center'` )
      ( `  approvedOn @title: 'Approved on'` )
      ( `` )
      ( `// not part of the tree: no drafts` )
      ( `@readonly` )
      ( `entity Statuses as projection on ZR_ACAPDemoStatus` )
      ( `  key status` )
      ( `  localized text` )
      ( `  composition texts : StatusTexts[] on status = status` )
      ( `` )
      ( `@readonly` )
      ( `entity StatusTexts as projection on ZR_ACAPDemoStatusText` )
      ( `  key status, locale` )
      ( `  text` )
      ( `` )
      ( `// a tree with drafts: the draft of a node takes its place in the tree, below its new parent if it has one` )
      ( `@odata.draft.enabled` )
      ( `@odata.draft.table: zacap_dmo_catg_d` )
      ( `@title: 'Category'` )
      ( `@hierarchy: Parent` )
      ( `@cds.search: { name }` )
      ( `@cds.odata.valuelist` )
      ( `entity Categories as projection on ZR_ACAPDemoCategory` )
      ( `  key categoryId @title: 'Category ID'` )
      ( `  name     @title: 'Name' @mandatory` )
      ( `  parentId @title: 'Parent category'` )
      ( `  association Parent : Categories on parentId = categoryId` )
      ( `  association Children : Categories[] on categoryId = parentId` )
      ( `` )
      ( `// a stream with drafts: an upload goes to the draft, and replaces the file when the draft is made active` )
      ( `@odata.draft.enabled` )
      ( `@odata.draft.table: zacap_dmo_file_d` )
      ( `@title: 'File'` )
      ( `entity Files as projection on ZR_ACAPDemoFile` )
      ( `  key fileId @title: 'File ID'` )
      ( `  fileName   @title: 'Name'` )
      ( `  mimeType   @title: 'Type'` )
      ( `  changedAt  @title: 'Changed on' @cds.on.insert: $now @cds.on.update: $now @odata.etag` )
      ( `  content    @title: 'Content' @(Core.MediaType: mimeType,` )
      ( `               Core.ContentDisposition.Filename: fileName,` )
      ( `               Core.AcceptableMediaTypes: ['text/plain', 'text/csv', 'application/pdf', 'image/png', 'image/jpeg'],` )
      ( `               Validation.Maximum: '10MB')` )
      ( `` )
      ( `// late: a new ticket has a temporary key while it is a draft, and gets its number when it is saved` )
      ( `@odata.draft.enabled` )
      ( `@odata.draft.table: zacap_dmo_tick_d` )
      ( `@title: 'Ticket'` )
      ( `entity Tickets as projection on ZR_ACAPDemoTicket` )
      ( `  key ticketId @title: 'Ticket' @numberrange: ['ZACAP_DEMO', '01'] @numberrange.late` )
      ( `  title     @title: 'Title' @mandatory` )
      ( `  createdAt @title: 'Created on' @cds.on.insert: $now` ) ).
  ENDMETHOD.

ENDCLASS.
