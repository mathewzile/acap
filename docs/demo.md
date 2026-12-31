# ACAP demo: Projects and Tasks

Package `ZACAP_DEMO` (sub-package of `ZACAP`). Copy these objects to start a service of your own.

HTTP service `ZACAP_DEMO_HTTP` (handler `ZCL_ACAP_DEMO_HTTP`, routes `ZCL_ACAP_DEMO_ROUTES`):

| Path | Shows |
| --- | --- |
| `/projects` | The service `Projects`: nearly every feature without drafts |
| `/draft-projects` | The same tables with drafts |
| `/preview` | Fiori elements previews of both |
| `/projects-seed` | Resets the show data |

`showcase.http` is the walkthrough (VS Code extension REST Client). Server, user and password come from a `.env` file beside it.

## The service `Projects` (`ZCL_ACAP_DEMO_SERVICE`)

`define` returns the declaration, the constructor registers the handlers.

| Entity | Table entity | Shows |
| --- | --- | --- |
| `Projects` | `ZR_ACAPDemoProject` | `@mandatory`, `@Core.Immutable`, `@readonly`, `@assert.range`, `@assert` (the budget against the tasks), managed fields, ETag, `@UI` annotations, `@Common.SemanticKey`, side effects, a virtual property (`openTasks`), fields of other entities (`statusText`, `sponsor`) |
| `Tasks` | `ZR_ACAPDemoTask` | Composition of `Projects`, and an association back to it |
| `ProjectDetails` | `ZR_ACAPDemoProjectDetail` | To-one composition. `sponsor` is written through `Projects`. P3 and P5 have no details, so `null` |
| `ProjectTasks` | as `Projects` | A path over a to-many association: one row for each task, read only |
| `ProjectNames` | as `Projects` | Three fields only. No insert or delete; a `PATCH` keeps the hidden fields, and the project handler keeps the hidden duration right |
| `OpenProjects` | as `Projects` | `where`, and calculated fields (`budgetWithReserve`, `size`) |
| `MyProjects` | as `Projects` | `@restrict`: only the projects you created |
| `ProjectAnalysis` | as `Projects` | Grouping and totals: analytical table and chart |
| `ProjectEffort` | `ZI_ACAPDemoProjectEffort` | A CDS view entity |
| `Statuses`, `StatusTexts` | `ZR_ACAPDemoStatus`, `ZR_ACAPDemoStatusText` | `localized`, and the translations |
| `Categories` | `ZR_ACAPDemoCategory` | A tree (`@hierarchy`), value help, `@assert.target` for the parent |
| `Files` | `ZR_ACAPDemoFile` | A stream with upload checks, `@odata.mediaStream` |
| `Tickets` | `ZR_ACAPDemoTicket` | A key from a number range |
| `Tags` | `ZR_ACAPDemoTag` | A UUID key, and `@auth`: `ZCL_ACAP_DEMO_AUTHORITY` refuses delete (403) |
| `Memos`, `MemoTasks`, `FirstMemo` | `ZR_ACAPDemoMemo` | `@upsert`, a long text, a singleton |
| `LogSwitches` | `ZR_ACAPLogConfig` | The switches of the request log, `@assert.range enum`. Do not expose it like this in a real service |

| Operation | Shows |
| --- | --- |
| `Approve` | An action on a project, with a message, a 409, and `@Common.IsActionCritical` |
| `PlanEffort` | A list of structures as parameter, a structure as result |
| `OpenTasks`, `DailyBudget`, `TotalBudget` | Functions: bound, with a parameter, unbound |

They are in `ZCL_ACAP_DEMO_OPERATIONS`. With `Prefer: respond-async` they run in the background (needs bgPF, `guide.md`).

## Handlers

`ZCL_ACAP_DEMO_PROJECT_HANDLER` and `ZCL_ACAP_DEMO_TASK_HANDLER` run before create and update. The rules are in a static method `apply`, so unit tests do not need HTTP.

| What | Where | Pattern |
| --- | --- | --- |
| Check several fields together | project: end date not before start date | Raise 400 with `target` = the property |
| Derive from inputs | project: `durationDays` = end - start | Compute on every create and update; same inputs, same answer |
| Set by a rule | project: `status` = N on create, R when the budget is above 100,000 | On update compare `data` with `old`, so that only a change of the budget triggers it |
| Derive from a change of one field | task: `doneOn` = today when `done` becomes X, cleared when reopened | `old-done <> 'X' AND data-done = 'X'` |
| Refuse by state | task: a finished task cannot be edited (409) | Look at `old` |

`ZCL_ACAP_DEMO_VIRTUALS` runs after read: it fills `openTasks` with one `SELECT` for all rows.

**Tests** use mock data: `zcl_acap_mock=>insert( table data )` in `setup`, `zcl_acap_mock=>discard( )` in `teardown`. It inserts into the real table entity and rolls back.

## Projects with drafts (`ZCL_ACAP_DEMO_DRAFT_SERVICE`)

The same table entities. Each entity names its draft table with `@odata.draft.table`.

| Entity | Shows | Draft table |
| --- | --- | --- |
| `Projects`, `Tasks`, `ProjectDetails` | A tree of compositions | `ZACAP_DMO_PROJ_D`, `ZACAP_DMO_TASK_D`, `ZACAP_DMO_DETL_D` |
| `Steps` (`ZR_ACAPDemoStep`) | A tree table in the object page: `@hierarchy` on a composition of `Projects`, UUID keys | `ZACAP_DMO_STEP_D` |
| `Categories` | A tree table in the list report | `ZACAP_DMO_CATG_D` |
| `Files` | A stream | `ZACAP_DMO_FILE_D` |
| `Tickets` | `@numberrange.late` | `ZACAP_DMO_TICK_D` |

- The active entities have the handlers of `/projects`, registered with the event `save`.
- `ZCL_ACAP_DEMO_DRAFT_HANDLER` works on drafts: it gives a new task its number (`taskNo` is read only, so Fiori elements asks for nothing), shows `durationDays` while the dates are edited, and counts `openTasks` in the draft.
- `/projects` knows nothing of the drafts: a change there goes to the active project directly, and activating a draft made before it writes only what differs.

## Fiori elements previews

Index with links to all of them: `<host>/sap/bc/http/sap/zacap_demo_http/preview`. One preview: `.../preview/<service>/<entity>/flp.html#app-preview`. How it works: `guide.md`, Fiori elements preview.

The demo shows it on every system (`*` in `ZCL_ACAP_DEMO_ROUTES`), productive ones too. **In your own service list the IDs of your development systems instead.**

| Open | Shows |
| --- | --- |
| `preview/projects/Projects` | Own `UI` annotations: columns, status colours, sections, action Approve |
| `preview/projects/ProjectAnalysis` | Chart and analytical table with totals |
| `preview/projects/Categories` | Tree table, columns made by the preview |
| `preview/draft-projects/Projects` | Create, edit and discard with drafts; `Steps` as a tree in the object page |

Every entity of the two services has one, except the singleton `FirstMemo`.

## Show data

`GET .../projects-seed` (`ZCL_ACAP_DEMO_SEED`) resets it: 5 projects, 18 tasks, 3 tags, 2 memos, 2 files, 4 steps of P1, and no tickets.

- It **deletes** what is in those tables, and commits. Missing statuses and texts are added; `Categories`, `LogSwitches` and drafts stay as they are.
- `?volume=10000` adds that many further projects with three tasks each (at most 20,000), for speed measurements; `&tasks=20` gives each of them more tasks. Run it without `volume` to get the small set back. Figures: `guide.md` section 9.
- It is a plain `GET` without a CSRF token: do not mount such a route in a real service.
