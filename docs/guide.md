# ACAP user guide

ACAP (ABAP CAP) serves CDS table entities as an OData v4 service on AXP. Package `ZACAP`, demo in `ZACAP_DEMO`. OData support: `feature-matrix.md`. Roadmap: `roadmap.md`. Demo: `demo.md`. Design: `design.md`.

"The test system" in these documents is an SAP S/4HANA system on premise with ABAP Cloud and UI5 1.136. Statements about it can differ on another release.

## 1. Build a service in six steps

1. Have a CDS **table entity** (`define table entity`, client dependent). ACAP exposes table entities and CDS view entities (read only); it does not define them.
2. Create a class that inherits from `zcl_acap_service` and redefine `zif_acap_service~define`. It returns a `string_table`: the declaration (section 2).
3. In the constructor register handlers for your own rules (section 3), and set `authority` if you use `@requires`, `@auth`, or `@restrict` with `to` or `$user.<attribute>`.
4. Mount the class in an HTTP service: `app->subtree( path = '/myservice' handler = NEW zcl_my_service( ) )`. The HTTP service object itself is created in ADT.
5. Check the declaration: press **F9** in the class of the service (see below).
6. Test: `GET /myservice/$metadata`, then `GET /myservice/Orders?$top=5`. A write needs a CSRF token (`X-CSRF-Token: Fetch` on a GET, then send it back).

Copy `ZCL_ACAP_DEMO_SERVICE` and its handlers; they use every feature.

**Check with F9.** Every service class can be run in ADT (*Run As > ABAP Application (Console)*), because `ZCL_ACAP_SERVICE` has the interface for it. Activate the class first. The console says whether the declaration is correct, and otherwise the first mistake with its line:

```
ZCL_MY_SERVICE: the declaration is wrong
line 12: <what is wrong>
  <the line of the declaration>
```

The line is counted in the declaration, not in the class. It checks the annotations of all vocabularies too, reads no data and changes nothing. The constructor of your class must work without parameters. Nobody has to press F9: without it the first request answers 500 with the same text.

## 2. The declaration

One entity per block. **Annotations are those of CAP**, with the same names, values and defaults where CAP has a counterpart. Those of an entity, action or function stand above it; those of a field stand to the **right** of the field. All fields of the table are exposed; a field is listed to annotate it, to give it another name or to say its capitals (below). Keywords are case free, and a line starting `//` is a comment.

**An entity can be created, changed and deleted unless you say otherwise**, as in CAP. Write `@readonly` above every entity that clients must not change, and above every CDS **view** entity: ACAP cannot tell a view from a table, so without it a write fails in the database.

```
service Orders

@title: 'Order'
@cds.search: { customer }
@cds.query.limit: 500
entity Orders as projection on zshop_order
  key orderId;
  customer   @title: 'Customer' @mandatory;
  total      @readonly;
  discount   @assert.range: [0, 100];
  status     @assert.range enum { New = 'N'; Approved = 'A' };
  changedAt  @cds.on.insert: $now @cds.on.update: $now @odata.etag;
  virtual rating : Integer;
  composition Items : Items[] on orderId = orderId;

@readonly
entity Items as projection on zshop_item
  key orderId, itemNo;
```

- A statement ends with its line or with `;`. While a `(`, `[` or `{` is open it goes on in the next line; that is how a long annotation is wrapped.
- Annotate one field per line. A list (`key a, b`, `fileName, mimeType`) takes no annotations.
- Values: none (= `true`), `true`/`false`, `'text'` (a quote inside is written twice), numbers, `#symbol`, a field or `$now`/`$user`, `[...]`, `{...}`, `(condition)`.
- These mean the same: `@a.b: 1 @a.c`, `@a: { b: 1, c }` and `@(a.b: 1, a.c)`.
- An annotation ACAP does not know is a declaration error (CAP ignores it), so a mistyped `@restrict` is not lost.

### Property names

Name table fields in camelCase, as in CAP (`projectId`, not `project_id`), and write them the same way in the declaration.

- A table only knows capitals (`PROJECTID`), so **the capitals of a property come from the declaration**. A field is `startDate` in the service when some entity on that table writes it so, in its key line, in a field line (annotated or bare: `fileName, mimeType`) or in a link. A field of two words that the declaration never writes is served in lower case (`startdate`).
- Spelling it once is enough for all entities on the same table. Two different spellings of one field are a declaration error.
- **Alias:** `projectId as externalProjectNumber` exposes the field under another name, in that entity only. It works in key and field lines, with annotations: `key projectId as id`, `name as title @mandatory`. Links, annotations and ABAP code still use the field name; URLs, bodies, `$metadata` and the `where` of `@restrict` use the alias.
- Field names with underscores still work: `order_id` becomes `orderId`.
- In ABAP nothing changes: names are case free, but a dynamic `ASSIGN COMPONENT` needs the name in capitals (`` `PROJECTID` ``).

An annotation inside a comment (`// @readonly`) is refused (`Write annotations without //`), so that an `@auth` cannot be lost.

### Lines and annotations

| Line | Meaning |
| --- | --- |
| `service Name` | The service name (first line) |
| `entity Set as projection on table_entity` | Exposes the table entity as entity set `Set` |
| `entity Set as projection on table_entity { a, b as c }`, `... excluding { d }` | Exposes some of the fields only (below) |
| `entity Set as projection on table_entity { ... } where <condition>` | Only the rows of the condition; calculated fields in the list (below) |
| `key a, b` | The key fields (needed for a view entity; for a table entity you still name them) |
| `composition Items : Items[] on f = f` | The children the parent owns: deep create, deep update, cascading delete |
| `composition Details : Details on f = f` | Without `[]`: one child. An object in the JSON instead of a list; `Orders('A')/Details` takes GET, PATCH, PUT and DELETE. The links must cover the whole key of the child, else it is a declaration error (so a forgotten `[]` is noticed) |
| `localized name` | The text in the language of the user (below) |
| `association Project : Projects on f = f` | To-one navigation, read only: `/Project`, `$expand`, `$filter`, `$orderby` through it |
| `association Children : Categories[] on f = f` | To-many navigation (`[]`), read only: `/Children`, `$expand`, `any`/`all`, `$count`. An entity may point at itself: that is how a tree is declared (`Parent` to-one, `Children` to-many), and what `$levels` needs |
| `virtual name : Type` | A property with no column, filled by an `after` handler for `read`. Takes `@title` and `@description` only |
| **Above `entity`** | |
| `@readonly` | No writes (405) |
| `@Capabilities.InsertRestrictions.Insertable: false`, `...UpdateRestrictions.Updatable: false`, `...DeleteRestrictions.Deletable: false` | Takes away one kind of write (405) |
| `@cds.search: { a, b }` | The fields `$search` looks at. Without it: all text fields. `{ a: false }` leaves one out, `@cds.search: false` switches it off. Also paths (`Items.product`) and associations (`customer` as the name of one: its text fields too). The `@auth` and `@restrict` of the other entity are not checked for it: naming it here is on purpose |
| `@cds.query.limit: N` or `{ max: N }` | Page size of this set (1 to 10000) |
| `@odata.singleton` | One entity, addressed by its name (`GET FirstMemo`): the first row in key order. It can be updated, nothing else |
| `@restrict: [{ grant, to, where }]` | Which rows a user may read and change (below) |
| `@title`, `@description` | Label and description in `$metadata`; also on fields |
| `@cds.odata.valuelist` | The entity is the value help of fields that point at it (below) |
| `@Common.SideEffects` | What a user interface reads again after a change (below); also above an action |
| `@hierarchy` or `@hierarchy: Parent` | The entity is a tree that a tree table can show (below). The value names the association to the parent, needed when more than one could be it |
| `@Aggregation.ApplySupported` | Analytical tables and charts work on the entity (section Analytical tables and charts) |
| `@UI...`, `@Common...`, `@Capabilities...`, `@Analytics...`, `@Communication...`, `@PersonalData...` | How a user interface shows the entity (sections User interface annotations and Annotations of other vocabularies); others of them also right of a field, on associations, operations and parameters |
| `@odata.draft.enabled` | The entity and its compositions have drafts (section Drafts) |
| `@odata.draft.table: table` (ACAP only) | The database table that holds the drafts of this entity |
| `@upsert` (ACAP only) | PUT and PATCH may create. Not together with drafts |
| `@auth: { object: 'OBJ', field: 'value' }` (ACAP only) | Authorization object checked for the entity, with at most 3 fixed fields (needs `authority`; demo: `Tags` and `ZCL_ACAP_DEMO_AUTHORITY`) |
| `@requires: 'ZSHOP_USER'` | Who may use the entity; also above `service`, an action or a function (section Who may use what) |
| `@assert.unique.<name>: [a, b]` | No two rows with the same values (section Checks of values) |
| `@odata.mediaStream: content` | The entity is a file: `Files('F1')/$value` (section Files and binary data) |
| **Right of a field** | |
| `@mandatory` | Must be sent on POST, PUT and PATCH (400 with one detail per field) |
| `@Core.Immutable` | A PATCH that changes it is 400 |
| `@readonly` or `@Core.Computed` | The client cannot send it; handlers set it |
| `@assert.range: [min, max]` | Smallest and largest value of a number, date (`'2026-12-31'`) or time stamp (`'2026-12-31T23:59:59Z'`). `_` leaves a side open, `(0)` excludes the value itself. 400 otherwise |
| `@assert.range enum { New = 'N'; Approved = 'A' }` | The values a client may write; listed in `$metadata`. Without `@assert.range` the `enum` is not checked and not listed |
| `@assert.format: 'regex'` | The whole text must match the regular expression (PCRE). 400 otherwise |
| `@assert: (case when ... then 'message' end)` | A rule over several fields, also of other entities (section Checks of values). 400 with the message |
| `@assert.target` | Right of a to-one association: the entity it points at must exist (section Checks of values) |
| `@cds.on.insert: $now` or `$user` | ACAP fills the field on create |
| `@cds.on.update: $now` or `$user` | ACAP fills it on every change. Needs `@cds.on.insert` with the same value beside it |
| `@odata.etag` | ETag from this field (`W/"value"`); `If-Match` is checked on PATCH, PUT, DELETE |
| `@Core.MediaType: m_field` | The field (a `rawstring`) is a stream property: raw upload and download. `m_field` keeps its media type |
| `@Core.ContentDisposition.Filename: n_field` | For a stream: the field with the file name, sent as `Content-Disposition` |
| `@Core.ContentDisposition.Type: 'inline'` | For a stream: the browser shows it instead of saving it (section Files and binary data) |
| `@Core.AcceptableMediaTypes: ['type/subtype', 'type/*']` | For a stream: the types it takes (415 otherwise), and the first bytes must be those of the declared type where known |
| `@Validation.Maximum: '5MB'` | For a stream: the size limit (413); `KB`, `MB` or bytes |
| `@Common.ValueList`, `@Common.ValueListWithFixedValues` | Value help of this field (below) |
| `@Aggregation.default: #SUM` | How the values are put together when they are grouped: `#SUM`, `#AVG`, `#MIN`, `#MAX`, `#COUNT_DISTINCT`. Needs `@Aggregation.ApplySupported` |
| `@Measures.ISOCurrency: field`, `@Measures.Unit: field` | The field that holds the currency or the unit of this amount. Shown with it, and amounts in different currencies are never added up |
| `@numberrange: ['OBJECT', '01']` (ACAP only) | Right of a key: ACAP draws it from the number range object on create (interval `01` if left out). A third value is the subobject: a text in quotes, or a field that holds it |
| `@numberrange.late` (ACAP only) | Beside `@numberrange`: the number is drawn when the entity is saved, not when the draft is made |
| **Operations** (section Actions and functions) | |
| `action Name on Set ( p : Type ) returns Type` | POST `Set('K')/Name`; without `on` it is unbound |
| `function Name on Set ( p : Type ) returns Type` | GET `Set('K')/Name(p=1)` |
| `type Name { a : Type; b : Type }` | A structure for parameters and results |

UUID keys (`raw16`): the client may leave them out; ACAP generates one. A key may be string, integer, GUID, date, decimal, time of day or timestamp.

`null` passes `@assert.range` and `@assert.format`; `@mandatory` is what refuses it. Values that a handler sets are not checked against them.

### Some of the fields

As CAP's projection list. It works on writable entities too.

```
entity ProjectNames as projection on ZR_ACAPDemoProject {
  key projectId,
  name     @title: 'Name' @mandatory,
  endDate  as finishedOn
}
  changedAt @cds.on.insert: $now @cds.on.update: $now    // hidden, and still filled

entity A as projection on ZR_ACAPDemoProject excluding { budget, createdBy }
  key projectId
entity B as projection on ZR_ACAPDemoProject { *, name as title } excluding { name }
  key projectId
```

- `{` starts on the `entity` line. An item is `[key] field [as alias] [annotations]`, or `*` for all fields. Without braces every field is exposed.
- `virtual`, `enum`, compositions, associations and annotation lines stay below the entity.
- To give a field an alias next to `*`, name it in `excluding` as well (entity `B`).
- An item can also be a field of another entity, or a calculated field (next sections).

What happens to a field that is left out:

| Use | Result |
| --- | --- |
| Read, any query option, property path, `$metadata` | Unknown: the same answer as for an invented name |
| Sent in a body | 400 |
| PATCH and PUT | **The stored value is kept**, also in children that a deep PUT or PATCH sends again with the same key |
| POST | Initial, unless a `before` handler fills it. If the table needs it, switch insert off |
| `@cds.on.insert`, `@cds.on.update` | Allowed: ACAP fills it. A hidden change date gives no `Last-Modified` |
| Key, link field, or any other annotation on it | Declaration error |
| `before` handler, `after` handler of a write | `data` and `old` hold it |
| `after` handler of a read | Not read, so empty in `rows` |

**Handlers belong to an entity, not to a table.** If a handler keeps derived fields right, register it for the second entity too. The demo does this for `ProjectNames`: without it, a new end date would leave the hidden `durationDays` wrong. A handler's message names its target by the field name (`endDate`), not by the alias.

### Fields of other entities

As CAP's path expressions: navigation names, then a field. Only in the field list.

```
entity Projects as projection on ZR_ACAPDemoProject {
  *, Status.text as statusText, Details.sponsor
}
  key projectId
  composition Details : ProjectDetails on projectId = projectId
  association Status  : Statuses on status = status

entity ProjectTasks as projection on ZR_ACAPDemoProject {      // one row per task
  key projectId, name, key Tasks.taskNo, Tasks.title, Tasks.effort as taskEffort
}
  association Tasks : Tasks[] on projectId = projectId
```

Without `as` the last name is the property name. These fields work like any other in every query option.

| Path over | Rows | Writable |
| --- | --- | --- |
| To-one **association** | One | No (`Core.Computed`; ignored when sent, like every read-only field) |
| To-one **composition** | One | **Yes**, unless `@readonly`: `PATCH Projects('P1') {"sponsor":"x"}` creates or changes the child |
| Several steps, or an association first | One | No |
| **To-many**, at most one step of the path | **One per child** | The whole entity is read only (405). The child's key must be part of the declared key |

- It is a `LEFT OUTER JOIN`. No target row gives `null`. In a to-many entity a parent without children is one row with an empty child key.
- The path field and the nested object (`Details`) in the same body: 400.
- **Reading such a field does not check `@auth` or `@restrict` of the other entity.** Naming it in the list exposes it. Table: "Authorization across associations and compositions" below.
- `$compute` and `$apply` work the same way: a value made of a missing one is `null`, and its group is not the group of the empty value.
- Not possible: filters in the path (`Tasks[done = true].effort`), nested `author { name }`, and paths in the lines below the entity.

### Rows of a condition, and calculated fields

```
@readonly
entity OpenProjects as projection on ZR_ACAPDemoProject {
  key projectId,
  name, budget,
  budget * 1.2 as budgetWithReserve : Decimal(15,2),
  case when budget >= 10000 then 'large' else 'small' end as size : String(5)
} where status <> 'A'
```

The database works out both, so they can be used in every query option.

| Part | Rules |
| --- | --- |
| `where <condition>` | Other rows do not exist for this entity: 404 for a single one. On a writable entity a new row outside the condition is accepted, as in CAP, and cannot be read here afterwards. Drafts always show. Not possible for the target of a composition or with `@hierarchy` |
| `<expression> as name : Type` | Read only, and no key. The type may be left out; a text then has 255 characters and a decimal number 31 digits, 6 of them decimals. A whole number is an `Int64` |

### Texts in the user's language

```
entity Statuses as projection on ZR_ACAPDemoStatus
  key status
  localized text
  composition texts : StatusTexts[] on status = status

entity StatusTexts as projection on ZR_ACAPDemoStatusText
  key status, locale
```

As CAP's `localized`: the composition is called `texts`, its target has the key `locale` and a field of the same name. A read gives the text in the first language of `Accept-Language` (`de-ch`, then `de`), else the default text in the table itself. You create both tables; ACAP does not generate the text table as CAP does.

- Writing the field changes the default text. Write translations through `texts`.
- To show the text of a code in another entity, use a path: `Status.text as statusText`, and `status @Common.Text: statusText`.

### ETag and 304

The ETag speaks of the row only. When the answer also holds fields of other entities, localized or virtual fields, or `$expand`, a GET with `If-None-Match` is answered 200 with the data, never 304. Select only fields of the row to get a 304.

`$metadata` and the service document have an ETag too, a hash of the document. A browser sends it back by itself and gets 304 until the declaration changes. There is nothing to declare.

### Checks of values

```
@assert.unique.nameAndDate: [name, startDate]
entity Projects as projection on ZR_ACAPDemoProject
  key projectId
  name    @mandatory @mandatory.message: 'Give the project a name'
  budget  @assert.range: { $value: [0, 100000], message: 'The budget is 0 to 100,000' }
  association Status : Statuses on status = status @assert.target @assert.target.message: 'There is no such status'
```

| Annotation | Refused with |
| --- | --- |
| `@mandatory`, `@assert.range`, `@assert.format` | 400, one detail for each field |
| `@assert.target`, right of a to-one association | 400 `Value doesn't exist` when the link fields name no row. An empty link passes |
| `@assert.unique.<name>: [ fields ]`, above the entity | 409 `UNIQUE_CONSTRAINT_VIOLATION` when another row has the same values |

Each of these, but for `@assert.unique`, takes a message of your own, as `.message` beside it or as `{ $value: ..., message: '...' }`.

**Rules over several fields** are written as a condition with a message, as in CAP:

```
entity Projects as projection on ZR_ACAPDemoProject
  key projectId
  endDate  @assert: (case when endDate < startDate then 'The end is before the start' end)
  budget   @assert: (case
                       when budget is null then 'Enter a budget'
                       when budget < 1000 and exists Tasks[effort > 100] then 'Too low for the large tasks'
                     end)
```

The first condition that is true gives the message; when none is, the value is fine. The answer is 400 with the code `ASSERTION_FAILED`, the message, and the field as `target`. Several errors are all listed in `details`. The annotation begins in the line of the field and goes on in the next lines while its bracket is open.

| In a condition | Example |
| --- | --- |
| Fields of the entity, also those the request did not send | `endDate < startDate` |
| Fields over to-one associations | `Status.text = 'Closed'` |
| Is there a child? With a condition in `[ ]`, over several steps | `exists Tasks`, `not exists Tasks[effort > 100]`, `exists Items.Notes[noteText like 'stop%']` |
| User and time | `customer = $user`, `endDate < date($now)` |
| The functions of calculated fields; texts put together in the message | `then 'Too low for ' \|\| name` |

- **When:** after the write and the handlers, before the commit. So a check sees what handlers have set and everything else the request has written. If one fails, nothing of the request is saved.
- **Which rows:** every row that the request creates or changes, children included, with all their checks. A project is not checked again when only one of its tasks is written with a request of its own; write such a rule at the task, or send the tasks with the project.
- **Empty values:** `is null` is also true for an empty text and for 0, as for `@mandatory`. An empty date is before and after nothing: `endDate < startDate` is not true while one of them is empty.
- **Not possible** on virtual, calculated and stream fields, nor on fields of other entities.
- **Cost:** one `SELECT` for each entity with checks and up to 500 rows: a few milliseconds for one row, 50 to 100 ms for 500. Requests of `/$each` are checked one by one.

### Differences from CAP

- An unknown annotation is an error, and so are mistakes in `UI` annotations, where CAP warns or says nothing. `$metadata` in JSON names the type of a record wherever it is not the declared one, CAP only where `$Type` is written.
- `@assert.format` is PCRE as ABAP runs it, and must match the whole text.
- `@assert.unique` is checked with a `SELECT` before the write. Two requests at the same moment can both pass; only a unique index on the table is strict.
- `where` of `@restrict` takes no `exists`: use `any` in `$filter` syntax.
- `@Aggregation.ApplySupported` is written without the record CAP wants, and `@Aggregation.CustomAggregate` is left out: ACAP works both out. CAP leaves the total of mixed currencies empty for `@Semantics.amount.currencyCode`, ACAP for `@Measures.ISOCurrency` and `@Measures.Unit`.
- Annotations that exist only in ACAP are listed in the next section.

### Annotations that only ACAP has

Everything else in the table above is written as in CAP.

| Annotation | Where | Meaning | Why CAP has none |
| --- | --- | --- | --- |
| `@odata.draft.table: zshop_order_d` | Above every entity of a tree with drafts | The database table of the drafts | CAP creates its draft tables itself |
| `@numberrange: ['OBJECT', '01']` | Right of a key | Key from a number range object, drawn on create | Number ranges are ABAP |
| `@numberrange.late` | Beside `@numberrange` | Drawn on save, as late numbering in RAP | The same |
| `@auth: { object: 'OBJ', field: 'value' }` | Above an entity | Check of an authorization object | CAP has roles (`@restrict`, also in ACAP) |
| `@upsert` | Above an entity | `PUT` and `PATCH` on a missing key create the row | CAP always allows it; ACAP only where you say so |

`@hierarchy` is CAP's. Only its need for an association in the table entity is ACAP's (section Trees).

### Value help

Short form: `@cds.odata.valuelist` above the entity to choose from. Every field that links to it through a to-one `association` gets a `Common.ValueList` in `$metadata`. Choosing a row fills the link fields; the `@cds.search` fields of the entity are shown beside them, and its `@title` is the heading.

```
@title: 'Project'
@cds.search: { name }
@cds.odata.valuelist
entity Projects as projection on ZR_ACAPDemoProject
  key projectId;

entity Tasks as projection on ZR_ACAPDemoTask
  key projectId, taskNo;                                      // projectId gets the value help
  association Project : Projects on projectId = projectId;
```

To write it yourself, on the field (this wins over the short form):

```
  category @Common.ValueListWithFixedValues @Common.ValueList: {
             CollectionPath: 'Categories', Label: 'Category',
             Parameters: [
               { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: category, ValueListProperty: 'categoryId' },
               { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'name' } ] }
```

The entity set and the fields are checked when the service starts. `ValueListWithFixedValues` asks for a drop-down list. A value help does not check what is written; `@assert.target` does (section Checks of values).

### Side effects

```
@Common.SideEffects #dates: { SourceProperties: [startDate, endDate], TargetProperties: ['durationDays'] }
entity Projects ...

@Common.SideEffects: { TargetProperties: ['status', 'statusText'], TargetEntities: [Tasks] }
action Approve on Projects ( reason : String ) returns Projects
```

Tells a user interface what to read again after a change of the sources, or after the action. `#name` is needed for a second one on the same entity. Paths go over navigations (`'Tasks/effort'`) and are checked. On an action bound to one entity only targets are written. This is metadata only: ACAP itself does nothing with it. Fiori elements uses it on pages with drafts: it reads the targets again when the focus leaves the source fields.

### Trees (`@hierarchy`)

For the tree table of Fiori elements and UI5, as in CAP: one annotation above the entity.

```
@hierarchy: Parent
entity Categories as projection on ZR_ACAPDemoCategory
  key categoryId
  association Parent : Categories on parentId = categoryId
```

The table entity needs the same association, named `_` and the name of the ACAP association. The database builds the tree from it:

```
_Parent : association of many to one ZR_ACAPDemoCategory on _Parent.categoryId = $projection.parentId;
```

Without it the declaration is refused, and the message contains the line to add. Adding it does not change the database table.

- **Needed:** one key field (a text of up to 128 characters, a whole number or a UUID) and a to-one association of the entity to itself. The key and the parent field have the same type (two texts may differ in length). Without a value ACAP takes the only association that fits; with several it asks for the name.
- **The qualifier** is the entity set and `Hierarchy`, here `CategoriesHierarchy`. In the manifest of the app: `"tableSettings": { "hierarchyQualifier": "CategoriesHierarchy", "type": "TreeTable" }`.
- **Four properties are added:** `LimitedDescendantCount`, `DistanceFromRoot`, `DrillState` (`expanded`, `collapsed`, `leaf`) and `LimitedRank`. They have values after a hierarchical step of `$apply` and are `null` in any other read; the client cannot write, filter or sort by them (inside `$apply`, after the step, it can).
- **Requests:** `TopLevels` (what a tree table asks for), `ancestors`, `descendants` and `traverse`: `feature-matrix.md` section 6, examples in `showcase.http`.
- **Roots** are the rows whose parent is empty, does not exist, or is hidden from the user by `@restrict`.
- **Rings:** rows that are each other's parents, and a row that is its own parent, belong to no root and are left out of the tree, with all below them. An ordinary read shows them. ACAP does not check for rings on a write; do that in a `before` handler.
- **Size:** no limit in ACAP. The database works out the whole tree for each request, also to show one level: figures in section 9.

### Analytical tables and charts

For the analytical table (groups, subtotals, grand total) and the charts of Fiori elements:

```
@Aggregation.ApplySupported
@readonly
entity ProjectAnalysis as projection on ZR_ACAPDemoProject { projectId, name, status, budget, durationDays, Status.text as statusText }
  key projectId
  status       @Common.Text: statusText
  budget       @Aggregation.default: #SUM
  durationDays @Aggregation.default: #AVG
  association Status : Statuses on status = status
```

- **Measures** are the fields with `@Aggregation.default`. All other fields can be grouped, those of other entities too. Virtual properties, streams and long texts (`STRING`) are neither, so an analytical table cannot show them.
- **Requests:** `$apply=groupby((status),aggregate(budget))` uses the declared method; `aggregate(budget with max as top)` still chooses one. An average or a distinct count cannot be aggregated a second time (400). The default average of a small whole number (`Int32`) is an `Edm.Double`, others are `Edm.Decimal`.
- **Currencies and units:** with `amount @Measures.ISOCurrency: currency` a total is `null` when its rows have different currencies, with every method but `countdistinct`. `aggregate(amount,currency)` also returns the currency, or `null`. An analytical table then shows "Show Details" with one total for each currency.
- **Drafts:** works on an entity with drafts too. Fiori elements shows and adds up the active rows only.
- **Not the default:** Fiori elements uses the analytical table only when the manifest of the app says so:

```
"controlConfiguration": { "@com.sap.vocabularies.UI.v1.LineItem": { "tableSettings": { "type": "AnalyticalTable" } } }
```

- **The groups, totals and the chart** to start with are `UI` annotations (next section):

```
@Analytics.AggregatedProperty #budgetSum: { Name: 'budgetSum', AggregationMethod: 'sum', AggregatableProperty: budget, ![@Common.Label]: 'Total budget' }
@UI.Chart: { Title: 'Budget by status', ChartType: #Column, Dimensions: [status], DynamicMeasures: ['@Analytics.AggregatedProperty#budgetSum'] }
@UI.PresentationVariant: { GroupBy: [status], Total: [budget, durationDays], Visualizations: ['@UI.Chart', '@UI.LineItem'] }
entity ProjectAnalysis ...
```

- **Chart and table together** need `views` in the manifest of the app, else Fiori elements shows the chart alone. The preview writes it.
- **`GroupBy` is not applied by UI5 1.136** in the demo (field with a text, chart above the table); totals are. The user can still group in the table settings.

### User interface annotations (`@UI`)

All terms of the `UI` vocabulary, written as in CAP, plus `Analytics.AggregatedProperty`, `Communication.Contact` and `Communication.Address`, which they refer to. ACAP writes them to `$metadata` (XML and JSON) and does nothing else with them.

```
@UI.HeaderInfo: { TypeName: 'Project', TypeNamePlural: 'Projects', Title: { Value: name } }
@UI.SelectionFields: [ status, startDate ]
@UI.LineItem: [
  { Value: name, ![@UI.Importance]: #High },
  { Value: status, Criticality: (status = 'A' ? 3 : 0) },
  { $Type: 'UI.DataFieldForAction', Action: 'Projects.Approve', Label: 'Approve' }
]
@UI.FieldGroup #Money: { Data: [ { Value: budget }, { Value: Details.costCenter } ] }
@UI.Facets: [ { $Type: 'UI.ReferenceFacet', Label: 'Tasks', Target: 'Tasks/@UI.LineItem' } ]
entity Projects as projection on ZR_ACAPDemoProject
  key projectId
  budget  @UI.Hidden: (status = 'N')
  status  @Common.Text: statusText @Common.TextArrangement: #TextFirst
```

| Where | Terms, for example |
| --- | --- |
| Above an entity | `LineItem`, `HeaderInfo`, `Facets`, `FieldGroup`, `SelectionFields`, `Identification`, `DataPoint`, `Chart`, `PresentationVariant`, `SelectionVariant`, `CreateHidden` |
| Right of a field | `Hidden`, `HiddenFilter`, `Placeholder`, `MultiLineText`, `IsImageURL`, `DataFieldDefault`; also `@Common.TextArrangement` beside `@Common.Text` |
| Right of an association or composition | `Hidden`, `HiddenFilter` |
| Above an action or function | `FieldGroup`, `OperationParameterFacets`, `IsAIOperation` |
| Behind the type of a parameter | `Hidden`, `Placeholder`, `MultiLineText`, `ParameterDefaultValue`, also `@title`: `( reason : String @title: 'Reason' @UI.MultiLineText )` |
| Above `service` | `LeadingEntitySet` |

| Value | Written |
| --- | --- |
| Field, also of another entity | `status`, `Details.costCenter` |
| Another annotation | `'@UI.FieldGroup#Money'`, `'Tasks/@UI.LineItem'` |
| Fixed value of the vocabulary | `#High`; several where allowed: `[#work, #preferred]` |
| Record of another type than the default | `$Type: 'UI.DataFieldForAction'`. Without it a column is a `UI.DataField`; a facet always needs it |
| Annotation on a record | `![@UI.Importance]: #High` inside it. On a whole list: `{ $value: [...], ![@UI.Criticality]: field }` |
| Expression | In `( )`: `= != < <= > >= and or not`, `is null`, `in (1, 2)`, `+ - * /`, `\|\|`, `a ? b : c`, `case when`. Or `{ $edmJson: ... }` |
| Several terms at once | `@UI: { LineItem: [...], Facets: [...] }` |

- **Checked:** term and place, properties, types, fixed values, fields, paths and the actions of the service. ACAP refuses what CAP only warns about. An annotation that is referred to (`'@UI.FieldGroup#Money'`) need not exist, as in CAP.
- **When:** place and spelling of a term when the service starts; everything inside it only when `$metadata` or the preview is read, with 500 and the line. Reads and writes go on, and do not pay for the check. F9 (section 1) finds such mistakes.
- **Not possible:** text keys (`{i18n>...}` is written as it stands), enum values inside an expression (write the number), `annotate` as a statement of its own.

### Annotations of other vocabularies

The terms of `Common`, `Core`, `Capabilities`, `HTML5`, `Communication`, `PersonalData` and `Analytics` that matter for a user interface are written and checked like those of `UI`.

| Use | Terms, for example |
| --- | --- |
| Above an entity | `@Common.SemanticKey`, `@Common.SemanticObject`, `@Capabilities.FilterRestrictions`, `@Capabilities.NavigationRestrictions`, `@PersonalData.EntitySemantics` |
| Right of a field | `@Common.QuickInfo`, `@Common.IsUpperCase`, `@Common.FilterDefaultValue`, `@Common.FieldControl`, `@Communication.IsEmailAddress`, `@PersonalData.IsPotentiallyPersonal` |
| Above an action or function | `@Core.OperationAvailable: (:in.status <> 'A')`, `@Common.IsActionCritical`, `@title`, `@description` |
| In a record of `@UI` | `![@HTML5.CssDefaults]: { width: '10em' }` |

Some of them also change what ACAP does:

| Annotation | Effect |
| --- | --- |
| `@Common.FieldControl: #Mandatory`, `#ReadOnly` | The same as `@mandatory`, `@readonly`. With an expression it only informs the user interface |
| `@Capabilities.InsertRestrictions.Insertable: false` and its counterparts for update and delete | 405. With an expression (`Updatable: (status <> 'A')`) it only informs the user interface: refuse the write in a handler |

`@Common.ValueList #name` gives a field a second value help.

### Fiori elements preview

As the preview of a RAP service binding: a list report with object pages for every entity set, without writing an app. Mount it beside the services:

```abap
DATA(projects) = NEW zcl_acap_demo_service( ).
app->subtree( path = `/projects` handler = projects ).
app->subtree( path    = `/preview`
              handler = NEW zcl_acap_preview( systems = VALUE #( ( `DEV` ) )     " your development system
                          )->add( path = `/projects` service = projects ) ).      " the path of the line above
```

Open `.../<HTTP service>/preview` in a browser: it lists the entities of all services added, with a filter. One preview is `.../preview/projects/ProjectAnalysis/flp.html`: the path of the preview, the path of the service, the entity.

- **Any ACAP service** can be shown, but none is by itself: add it with `add( )`, with the path it is mounted at.
- **One HTTP service can hold several declaration classes,** each at its own path, which is why the path of the service is part of the address. A single one can sit at the root: `app->subtree( path = `/` handler = service )` after all other routes, and `add( path = `/` service = service )`. The address is then `.../preview/ProjectAnalysis/flp.html`.

- **Table type,** by the rule of the SAP Fiori generator: `@Aggregation.ApplySupported` gives an analytical table with totals, and with `UI.Chart` a chart above it, `@hierarchy` a tree table, anything else a responsive table. Inside an object page a list is never analytical.
- **What it shows:** the `UI` annotations of the entity. For each of `LineItem`, `HeaderInfo`, `Facets`, `SelectionFields` and `PresentationVariant` that is missing the preview makes one: all fields (a code with its text), a section for each composition with object pages up to three levels deep, and filters for codes with a text, fixed values or a value help. Labels come from `@title`. Singletons have no preview.
- **Editing** needs drafts, as always in Fiori elements.
- **Only on the systems listed** in `systems` (`SY-SYSID`). Everywhere else each address answers 404, as if it were not mounted, so nothing has to be switched off in a productive system. The list is there because no released API tells whether a system is productive: `T000` and `I_SAPClient` are not permitted in ABAP Cloud. All clients of a listed system have the preview. `*` in the list is every system, productive ones too: the demo does that, your own service should name its development systems.
- **It checks nothing itself** and shows no more than `$metadata`; the data comes from the service with all its checks. Views a user saves stay in the browser.
- **UI5** comes from the system: `/sap/public/bc/ui5_ui5/1/resources/sap-ui-cachebuster/`. Another place: `NEW zcl_acap_preview( systems = ... ui5 = `https://.../resources/` )`.
- **Where it runs:** tried on the test system (UI5 1.136). It uses released ABAP only, so it can be installed on BTP and in the public cloud, but **it was not tried there**: the UI5 path and the content security policy are to be checked.

### Drafts

A draft is a stored, unfinished version of an entity and everything below it. SAP Fiori elements needs it for Create and Edit. `@odata.draft.enabled` above the root is what CAP needs too. CAP creates the draft tables itself; in ACAP they are DDIC tables of yours, named with `@odata.draft.table`, the only annotation here that CAP does not have:

```
@odata.draft.enabled
@odata.draft.table: zshop_order_d
entity Orders as projection on zshop_order
  key orderId
  composition Items : Items[] on orderId = orderId

@odata.draft.table: zshop_item_d
entity Items as projection on zshop_item
  key orderId, itemNo
```

**The draft table** is an ordinary database table: the client, the same key fields and columns as the table entity (names and types), and two more columns. A missing or different column is a declaration error.

```
define table zshop_item_d {
  key client      : abap.clnt not null;
  key orderid     : abap.char(10) not null;
  key itemno      : abap.numc(4) not null;
  product         : abap.char(40);
  draftuuid       : abap.raw(16);
  hasactiveentity : abap.char(1);
}
```

Who has which draft since when is in `ZACAP_DRAFT_ADM`, one table for all services.

| Request | What happens |
| --- | --- |
| `POST Orders` | A new draft. With `"IsActiveEntity":true` in the body an active entity, without a draft |
| `POST Orders(orderId='1',IsActiveEntity=true)/Shop.draftEdit` | Copies the active entity and its children into a draft |
| `PATCH`, `POST .../Items`, `DELETE` with `IsActiveEntity=false` | Changes the draft. Children are changed through their root |
| `POST ...(...,IsActiveEntity=false)/Shop.draftActivate` | Checks everything, writes what differs, removes the draft. Needs `If-Match` when the entity has an ETag |
| `DELETE ...(...,IsActiveEntity=false)` | Discards the draft |

- `IsActiveEntity` belongs to the key; left out it is `true`. A list holds the active entities and your own drafts.
- **Who:** only the user who made a draft sees and changes it. Others see `HasDraftEntity` and `DraftAdministrativeData/InProcessByUser`; every request to the draft itself is refused (404 to read it, 403 `DRAFT_LOCKED_BY_ANOTHER_USER` to change, save or discard it). 15 minutes after the last change another user can replace it (`draftEdit` without `PreserveChanges`): the old draft is deleted and a new one starts from the active entity. Drafts without a change for 30 days are removed when the next draft of that entity is made.
- **While there is a draft** the active entity cannot be changed (409) or deleted (403) directly.
- **Checks:** a draft may be incomplete. A value against `@mandatory`, `@assert.range` or `@assert.format` is stored and becomes a message in `DraftMessages`; `draftActivate` refuses it. A value that does not fit the type is 400 at once. When `draftActivate` is refused, by a check or by your handler, the messages stay with the draft; user interfaces show them at the field. The messages of `@assert` come and go with each change of the draft, also those of a parent whose children were changed; for a new draft they begin with the fields that were sent.

**Handlers.** The handlers of `Orders` run as before, when the draft becomes active: they validate and compute. For the draft itself register for `Orders.drafts`. Entity names and event names are those of CAP; `data` and `old` are rows of the table entity:

| Entity | Event | When |
| --- | --- | --- |
| `Orders.drafts` | `new`, `patch`, `discard` | A draft is created, changed, discarded (`create`, `update`, `delete` or `cancel` mean the same) |
| `Orders.drafts` | `read` (after) | Virtual properties of draft rows |
| `Orders.drafts` | `save` | Before the draft is made active, and after it |
| `Orders.drafts` | Name of an action | The action was called on a draft |
| `Orders` | `edit` | A draft is about to be made of the active entity |
| `Orders` | `save` | Short for `create` and `update` |

```abap
register( phase = zif_acap_handler=>phase-before entity = `Items.drafts` event = zif_acap_handler=>event-new
          handler = NEW zcl_shop_item_drafts( ) ).   " gives a new item its number
```

**Calculated fields,** as in CAP: fields over associations and compositions and `localized` texts are worked out on every read, from the draft where the other entity belongs to the tree. They are not stored. A field that a handler computes is empty or old in the draft unless a handler of `Orders.drafts` computes it too (the demo does, for `durationDays` and `openTasks`), and is computed again on activation. A `@readonly` field that only a draft handler sets is not taken over on activation, except a key.

**Files** (`@Core.MediaType`). An upload to the draft goes to the draft table. Until then `draftEdit` copies no content, and the draft shows the file of the active entity. The new file replaces it on activation; `DELETE .../content` removes it. An empty upload over an existing file counts as no change.

**Trees** (`@hierarchy`). Two cases, both as CAP:

| Tree table | What it shows |
| --- | --- |
| In the list report (`Categories`, the root itself has drafts) | Active nodes only, because Fiori elements asks for `IsActiveEntity eq true`. A node with a draft has the draft icon. Its changed values, a new parent and new drafts show after saving |
| In an object page (`Projects/Steps`, the tree is a composition) | The drafts of the project that is being edited: new, moved, changed and deleted nodes at once. A node can be created below one that is itself new |

A request without `IsActiveEntity eq true` gets the tree with your drafts in place of their active nodes. In `X@odata.bind`, `IsActiveEntity=false` finds a draft of yours inside a composition tree; a draft root cannot be referred to before it is saved. Give the nodes of an object page a UUID key: Fiori elements creates them without asking for one.

**`@upsert` is refused** together with drafts, as CAP does no upsert on drafts. Upsert is part of OData (a `PUT` or `PATCH` to a key that does not exist creates it), but a draft begins with `POST` or `draftEdit` and is saved with `draftActivate`, so there is nothing left for it to do.

**In the app:** write `@Common.SemanticKey: [orderId]` above the entity, else the list does not mark drafts. With it the list shows "Draft", "Locked by ..." and "Unsaved changes by ...", and the filter "Editing Status" works. Keys the user types are asked for in a dialog at Create; make them `@readonly` or `@numberrange` to avoid it.

**Limits:** one draft for each key. No `@upsert`, singletons or to-many paths in a tree with drafts. A number of a number range is taken when the draft is made, so a discarded one leaves a gap; `@numberrange.late` avoids it. An activation writes at most `max_write_items` list entries. Long lists cost more: figures in section 9.

### Number-range keys

```
entity Tickets as projection on ZR_ACAPDemoTicket
  key ticketId @numberrange: ['ZACAP_DEMO', '01'];
```

- On create ACAP draws the next number before your `before` handlers run, so they see the key. A value sent by the client on create is refused (400, `target` = the key); `null` or `""` count as not sent. `$metadata` marks it `Core.Computed`.
- A character key gets leading zeros up to its length (`000000000001`); a numc or integer key gets the number. A number that does not fit is a 500.
- The number range object (`NROB`, name up to 10 characters) is yours to create in ADT. Its number length domain must be one ABAP Cloud allows: `NUMC10` is refused on the test system; your own `NUMC` domain works (the demo uses `ZACAP_DEMO_NUM`, length 12).
- **Intervals are data, not part of the object.** Create them in each system (maintenance app, or `CL_NUMBERRANGE_INTERVALS` as `ZCL_ACAP_DEMO_SEED` does). Without one, a create is a 500.
- A number is used up even when the request is refused afterwards, and buffering leaves gaps.

**Late numbers.** `key ticketId @numberrange: ['ZACAP_DEMO', '01'] @numberrange.late` draws the number when the entity is saved, as late numbering in RAP:

- A draft has a temporary key, `_` and 9 characters, so the key must be a character field of 10 or more.
- The number is drawn on activation, after all checks of the declaration. A discarded or refused draft takes none. Children get the new key too.
- `before` handlers of the save still see the temporary key; `after` handlers see the number. If a handler refuses after the number was drawn, it is lost.
- `draftActivate` answers with the new key, and Fiori elements moves to it.
- Another draft that holds the temporary key in a field keeps it: save the entity it refers to first.
- Without a draft the number is drawn after the `before` handlers and the checks.

- In tests, hand the service your own `ZIF_ACAP_NUMBERS` (the protected attribute `numbers`), so no interval is needed.

### Long queries: `$query`

```
POST Projects/$query
Content-Type: text/plain

$filter=budget%20gt%200&$select=name
```

The same as `GET Projects?...`. The body may also be `application/x-www-form-urlencoded` or JSON (`{"$filter":"budget gt 0","$top":5}`). It needs a CSRF token like any `POST`. `@odata.nextLink` is an ordinary `GET` URL that carries the options, so it can be long again. The `QUERY` method on the collection URL takes the same bodies.

### Files and binary data

```
@odata.mediaStream: content
entity Files as projection on ZR_ACAPDemoFile
  key fileId;
  changedAt @cds.on.insert: $now @cds.on.update: $now @odata.etag;
  content   @(Core.MediaType: mimeType,
              Core.ContentDisposition.Filename: fileName);
```

The column is `content : abap.rawstring(0) null`. The other two are ordinary character fields.

| Request | Does |
| --- | --- |
| `PUT Files('F1')/content` | Stores the body as sent; `Content-Type` goes into `mimeType`. 204 |
| `GET Files('F1')/content` | The bytes, with the stored media type and `nosniff`. 204 when empty. With `Range: bytes=0-99` a part of them (206, or 416), also with `If-Range` |
| `DELETE Files('F1')/content` | Empties content and media type |
| `POST Files` with JSON | Creates the row. The content may come along as base64, else upload it next |
| `GET Files('F1')` | The row without the content, with `content@odata.mediaReadLink` and `content@odata.mediaContentType`. A `PUT` of the row leaves the content alone |

**Media entity.** `@odata.mediaStream: <field>` above the entity makes the row itself the file (`HasStream` in `$metadata`): `GET`, `PUT` and `DELETE Files('F1')/$value` work like `/content`, and `POST Files` with the raw bytes and their `Content-Type` creates a row. That last one needs a key that ACAP makes (UUID or `@numberrange`), else it is 400.

**Size and memory.** Browsers and other clients send and receive the raw bytes, and ACAP hands them to the database unchanged. But the server holds the whole file in its memory while it works on it, in both directions, and a `Range` request reads the whole file too. So keep very large files in an object store, and only the link to them in the entity.

- `max_media_size` of the service is the limit for one upload (default 10 MB, 413), for `PUT` and `POST` alike.
- AXP's `body_limit` applies first and defaults to 1 MB: raise it in your routes (the demo uses `body_limit( 10485760 )`).
- Nearly all of the time of an upload is transfer. ACAP's own work on 10 MB is about 16 ms.
- Only content sent as base64 in JSON, and a draft that becomes active, are converted once more.

**Upload checks.** `@Core.AcceptableMediaTypes` and `@Validation.Maximum` need no code and apply to every way content is written: raw, base64 in `POST` or `PATCH`, deep create. A `PATCH` that changes only the media type is checked too; content stored before a rule existed does not block changes to other fields. Signatures are checked for PDF, PNG, JPEG, GIF, WebP, ZIP and the Office formats (as ZIP); other types are taken on the client's word. `$metadata` carries `Core.AcceptableMediaTypes`. A larger `@Validation.Maximum` does not raise the two limits above. A `PUT` of the row keeps the content **and its media type** unless the body names another type.

**This is no virus scan.** A file with a correct signature can still be harmful, and the automatic scan of the ABAP environment does not cover HTTP Service requests (SAP Help, "Virus Scanning"). Scan in a `before` handler or outside SAP if you need it.

- **Shown or saved:** a download is an attachment, so an uploaded HTML file is not rendered on your origin. `@Core.ContentDisposition.Type: 'inline'` lets the browser show it, for PNG, JPEG, GIF, WebP, BMP, PDF and plain text only.
- Writes work like any property write: CSRF token, `If-Match` when the entity has `@odata.etag` (428 without), update handlers.
- A handler sees the new bytes and media type in `context->data`.
- A stream cannot be in `$filter`, `$orderby`, `$apply` or `$expand`, and not be a key, `@odata.etag`, `@mandatory` or `@Core.Immutable`. `$select` of it is ignored. In a multipart `$batch` it is 501; a JSON `$batch` takes it as base64url.
- A binary field without `@Core.MediaType` is an ordinary property: base64url in JSON, raw bytes on `.../field/$value`.

### References

```
POST Tasks                  {"taskNo":"0009","title":"x","effort":1,"Project@odata.bind":"Projects('P1')"}
PATCH Categories('PHONE')   {"Parent@odata.bind":"Categories('ROOT')"}
PUT Categories('PHONE')/Parent/$ref   {"@odata.id":"Categories('ROOT')"}
```

A bind fills the link fields of an association; `null` empties them. Read access to the target is checked. `/$ref` does the same with a request of its own: `PUT` and `DELETE` on a to-one association, `POST` and `DELETE` on a to-many one (`Categories('ROOT')/Children/$ref`). Compositions refuse it (405): a child belongs to its parent.

### Many rows in one request

```
PATCH Tasks
{"@context":"#$delta","value":[
  {"projectId":"P1","taskNo":"0090","title":"new","effort":2},
  {"@id":"Tasks(projectId='P1',taskNo='0004')","title":"changed"},
  {"@removed":{"reason":"deleted"},"@id":"Tasks(projectId='P1',taskNo='0005')"}]}

PATCH Projects('P1')   {"Tasks@delta":[{"taskNo":"0091","title":"nested","effort":1}]}

PATCH Tasks/$filter(done eq 'X')/$each     {"effort":0}
DELETE Projects('P1')/Tasks/$each
```

- **Delta:** a row that exists is changed, one that does not is created, one with `@removed` is deleted. Links can be set and removed (`$link`, `$deletedLink`). `Prefer: return=representation` returns the rows. `Tasks` without `@delta` in a `PATCH` still replaces the whole list. In an entity with drafts a delta changes the active rows or your drafts, by `IsActiveEntity` in each row.
- **`/$each`:** the same `PATCH`, `DELETE` or bound action (`POST`) for every row of the collection. The condition is a `/$filter(...)` segment, `$filter` or `$search`. **Without one it takes all rows.** Other options (`$top`, `$skip`) are 400.
- **All or nothing:** handlers, ETags (`@etag` in the row) and authorization run for each row, and one refusal rolls back all. With `Prefer: continue-on-error` a delta commits each row by itself and reports the failed ones; not inside a `$batch`.
- **`$batch`** takes `multipart/mixed` and JSON. In JSON, `atomicityGroup` makes several requests all or nothing, and `dependsOn` skips a request when an earlier one failed (424).

### Actions and functions

```
type PlannedTask { title : String(60); effort : Decimal(9,2) }
type Plan { taskCount : Integer; effort : Decimal(9,2) }

action PlanEffort ( tasks : many PlannedTask @mandatory ) returns Plan
action Approve on Projects ( reason : String ) returns Projects
function OpenTasks on Projects () returns Integer
```

- **Types** of parameters and results: simple ones (also with a length: `String(20)`, `Decimal(9,2)`), a declared `type`, an entity, and lists of them (`many X`, `array of X` or `X[]`).
- **Annotations** stand above the operation, or behind the type of a parameter. `@mandatory` there is checked (400).
- **In the handler** simple values come from `context->param( )` and go to `context->set_result( )`. For structures and tables:

```abap
context->param_data( EXPORTING name = `tasks` IMPORTING data = tasks ).
context->set_result_data( plan ).
```

- A function takes long or structured values as parameter aliases: `Load(ids=@i)?@i=["1","2"]`.

### Long actions and functions: `Prefer: respond-async`

In the constructor of the service: `async = abap_true.` An action or function sent by itself with `Prefer: respond-async` is then answered 202 with `Location: .../$async/<id>`, and runs in the background (bgPF) as the same user.

| Request on the status URL | Answer |
| --- | --- |
| `GET` while waiting or running | 202, `Retry-After` |
| `GET` when done | 200, `application/http` with the response of the action, `AsyncResult` header |
| `GET` when the background process failed | 200 with a 500 inside |
| `DELETE` | 204 cancels a waiting job or removes a result; 409 while running |

- **bgPF must run in the system.** It works through bgRFC: inbound destination `BGPF` (`SBGRFCCONF`) and a supervisor destination whose user is not locked. A job that stays at 202 is waiting there (`SBGRFCMON`); a locked supervisor user is a common cause.
- The background instance of your class is created **without constructor parameters**, so every parameter must be optional.
- Queuing commits (the job row and the bgPF unit). Results are removed after one to two days. A refusal inside the action rolls back, and is the result.

### Calling a service from ABAP

```abap
DATA(projects) = NEW zcl_acap_client( service = NEW zcl_acap_demo_service( ) request = context->request ).
DATA(one) = projects->get( `Projects('P1')?$expand=Tasks` ).
projects->update( path = `Projects('P1')` etag = `*` body = zcl_axp_json_tree=>parse( `{"name":"New"}` ) ).
projects->action( path = `Projects('P1')/Approve` body = zcl_axp_json_tree=>parse( `{"reason":"ok"}` ) ).
```

`get`, `get_text`, `create`, `update`, `delete`, `action`. No HTTP: the same `@auth`, handlers and rules, in the caller's transaction, and nothing is committed. A refusal is `zcx_axp_http_error`. `request` (optional) is what the handlers of that service see; inside a handler pass `context->request`. An entity with `@odata.etag` wants the ETag or `*`. Stream properties are not available.

**When a call fails.** ABAP Cloud has no savepoint, so a failed call cannot be undone by itself:

| The failed call | Effect if you catch the error |
| --- | --- |
| A read, or a write refused before any handler ran or row changed | None, go on |
| A write that had run a handler (also a refusing one) or changed a row | Inside an ACAP request, the whole request is refused with that error |

Outside an ACAP request (a job, a plain AXP handler), ask `zcl_acap_client=>take_failure( )` after catching and roll back if it returns an error.

### Independent transactions

ACAP builds nothing for this. ABAP Cloud has a second database connection with its own LUW, for your **own ABAP SQL**; its rows survive a `ROLLBACK WORK`:

```abap
DATA(audit) = cl_abap_sql_connection_builder=>service( `R/3*AUDIT` )->create( ).
INSERT zmy_audit FROM @entry OPTIONS CONNECTION @audit.
COMMIT CONNECTION @audit.      " stays, whatever happens to the request
```

It is only a partial counterpart of CAP's `cds.tx()`:

- Only statements that name the connection are in it. **`ZCL_ACAP_CLIENT` calls, EML and code without `CONNECTION` stay in the request's transaction.**
- Commit or roll back it yourself before you return: `ROLLBACK WORK` (what a refused request does) rolls back **every** connection that is still open.
- Do not change the same rows on both connections: the second waits for the first and the work process hangs. Use separate tables.

### Other systems

Not part of ACAP. Create a service consumption model in ADT from the remote `$metadata` (it generates the types and the client proxy) and call it from your handler with a communication target. ACAP cannot show a remote set as one of its entity sets.

### Who may use what: overview

As in CAP, **what declares nothing is open to every user who is logged on**. Declare a rule for each entity that needs one.

| Annotation | Protects | Refused with |
| --- | --- | --- |
| `@requires: 'ZSHOP_USER'` above `service` | Everything, `$metadata` too | 403 |
| `@requires` above an entity, action or function | That one | 403 |
| `@restrict` above an entity | Kinds of access, and rows (next section) | 403, 404 |
| `@auth` above an entity | The entity, by an authorization object with the activity of the request | 403 |

`@requires` names authorization objects, with fixed fields if needed (`'ZOBJ AREA=DEMO'`); a list means any of them. ACAP asks your `authority`. If a rule needs one and none is set, the answer is 403.

**Your `authority` class** implements `ZIF_ACAP_AUTHORITY` with your own `AUTHORITY-CHECK` statements, one for each object, because ABAP Cloud does not allow the object name to be a variable. The released `CL_AUTH_CHECK_FOR_BU` takes a variable, but only for users who have a business partner. ACAP does not use it, as not every user has one. If all of yours do, you can call it in your class (about 0.3 ms for each check).

### Rows per user (`@restrict`)

As CAP's `@restrict`: a list of grants above the entity. Grants are added together.

```
@restrict: [
  { grant: ['READ', 'UPDATE'], where: (createdBy = $user) },
  { grant: 'CREATE', where: (country = $user.countries) },
  { grant: '*', to: 'ZSHOP_ADMIN' } ]
entity Orders as projection on zshop_order
```

| Part | Meaning |
|---|---|
| `grant` | `READ`, `CREATE`, `UPDATE`, `DELETE`, `WRITE` (the last three), `*`, or names of bound actions and functions |
| `to` | An authorization object, asked through `authority`, with fixed fields if needed: `'ZOBJ AREA=DEMO'`. A list means any of them. Left out, `'any'` or `'authenticated-user'`: everyone who is logged on |
| `where` | A condition in brackets or quotes, with `=`, `<>`, `<`, `<=`, `>`, `>=`, `is null`, `and`, `or`, `not` and paths (`Order.createdBy = $user`). `$filter` syntax such as `Items/any(i:i/price gt 5)` works too; `exists` does not. Left out: every row |
| `$user` | The name of the user who is logged on |
| `<property> = $user.<name>` | One of the values `authority->attribute( name )` returns; none means no row |

| Request | What the user gets |
|---|---|
| Collection, `$count`, `$apply`, `$expand` | Only their rows |
| Single row outside their rows | 404 |
| `PATCH`, `PUT`, `DELETE`, bound action on such a row | 403 |
| Create of a row outside the `CREATE` condition | 403, nothing is kept |
| No grant for the event | 403 |
| A write through a parent (`Orders('A')/Items`) | Needs `UPDATE` on the parent, and the child's own rules |
| A write whose result they may not read | 204 without a body |

Limits:
- A client's `$filter`, `$orderby` or `$apply` cannot reach into another entity whose rows are restricted for them (403). `$expand` can, and shows only their rows.
- An `UPDATE` condition is tested on the row before the change, so a user can hand a row to someone else.
- Children deleted or replaced with their parent follow the parent's rules.
- On an action bound to the collection, only grants without `where` count.
- What a handler or action reads or writes with its own ABAP SQL is not restricted.

Cost (test system, 500 rows in one delta `PATCH`, one restriction): reads about the same; updates 5 to 10% slower; creates about 45% slower (0.45 ms a row: each new row is checked after its insert). Entities without `@restrict` run no extra query.

### Authorization across associations and compositions

Which rules of the **other** entity (association target or composition child) count. The entity in the URL is always checked. ACAP makes no difference between associations and compositions, except that only compositions can be written through the parent.

| Access to the other entity | Its `@auth` | Its `@restrict` | CAP Node.js |
|---|---|---|---|
| Path field in the field list (`Status.text`, `Details.sponsor`): **read** | **No** | **No** | Not checked |
| Path field of a to-one composition: **write** | Yes | Yes | Root only |
| Nested object or list in a body, write through the parent (`Orders('A')/Items`) | Yes | Yes | Root only |
| `$expand`, navigation (`Projects('P1')/Tasks`) | Yes, 403 | Yes, only their rows | `$expand`: not checked |
| `$filter`, `$orderby` and `$apply` over a path (`Project/name`) | Yes, 403 | Yes, 403 if the user sees only some rows | Not checked |
| Children deleted with their parent | Yes | No, the parent decides | Root only |

So ACAP is as open as CAP Node.js for path fields and stricter elsewhere. CAP's documentation says that Node.js does not regard associated entities and checks deep writes on the root only; it does not mention paths in a field list. To protect a value, do not name it in the field list: let clients use `$expand`.

**CDS access control (DCL).** ACAP reads with ABAP SQL and never with privileged access, so a DCL role applies to what it reads from a CDS **view** entity. For table entities SAP's documentation contradicts itself (the page on access control does not list them, the page on table entities says roles are possible), and it was not tried on the test system. So for tables use `@restrict`; a role would cover reads only.

## 3. Your own logic

`register( phase = before|on|after entity = 'Orders' event = create|update|delete|read handler = NEW ... )`. The handler implements `zif_acap_handler~handle( context )`.

- `context->data` is the row about to be written (on PATCH: stored row with the changes over it), `context->old` the stored row. Change `data` to derive fields.
- Raise `zcx_axp_http_error=>bad_request( message target )` (or `conflict`, ...) to refuse. The whole request is rolled back (ADR-001: the framework never commits; a refusal rolls back).
- `context->message( severity text target )` gives a warning or info in the header `sap-messages` without refusing.
- `after` + `read`: `context->set_virtual( row name value )` for a `virtual` property. It runs once per read for all rows: use one bulk SELECT.
- Actions and functions: an `on` handler whose event is the name in upper case. `context->param( name )` and `set_result( text )` for simple values, `param_data` and `set_result_data` for structures and tables (section 2, Actions and functions).

## 4. What it does for you

The supported OData features, versions, `$apply` and all their limits are listed in `feature-matrix.md`. On top of the protocol, ACAP fills the managed fields, checks values and authorizations, runs your handlers and keeps a request log (section 6).

## 5. Installing it, and the public API

**Install AXP first, then ACAP, into the same software component as your services.** Then nothing has to be released. This matters more than usual here: ACAP reads your table entities with dynamic ABAP SQL, and a background action creates your service class by name. ABAP Cloud checks the release state of such access at runtime as well, and answers "is unknown" or "does not exist".

| ACAP and AXP are in | What you need |
| --- | --- |
| The software component of your services (recommended) | Nothing |
| A local component (`ZLOCAL`) | ACAP may use the cloud objects of other components; your transportable code cannot use local objects. For trying out only |
| Another transportable component | C1 release of the list below, **and** a software component relation that lets ACAP use your component: SAP's checks do not list a table entity as an object type for C1 |

The demo (`ZACAP_DEMO`) is not needed: the framework and its unit tests do not use it.

Objects for the C1 release:

| Object | Use |
| --- | --- |
| `ZCL_ACAP_SERVICE` | Base class of a service; `register`, `authority`, `max_page_size`, `max_media_size`, `max_write_items`, `max_expand_total`, `max_batch_response`, `async` |
| `ZIF_ACAP_SERVICE` | `define` |
| `ZIF_ACAP_HANDLER` | `handle`; constants for phase and event |
| `ZCL_ACAP_CONTEXT`, `ZCL_ACAP_MESSAGES` | What a handler sees: `data`, `old`, `entity`, `param`, `param_data`, `set_result`, `set_result_data`, `message`, `set_virtual`; the severities |
| `ZIF_ACAP_AUTHORITY` | Authorization check for `@requires`, `@auth` and `@restrict` |
| `ZIF_ACAP_NUMBERS` | Replaces the number range object behind `@numberrange`, mainly in tests |
| `ZCL_ACAP_CLIENT` | Calls a service from ABAP, without HTTP |
| `ZCL_ACAP_MOCK` | Mock rows for unit tests |
| `ZCL_ACAP_ASYNC_JOB`, `ZIF_ACAP_ASYNC_STORE` | Run of a background request; the interface replaces the job table in tests |
| `ZIF_ACAP_META_READER`, `ZIF_ACAP_EXEC`, `ZIF_ACAP_MODEL`, `ZIF_ACAP_URL`, `ZCX_ACAP_DECLARATION` | Only because the signatures above use them |

The AXP objects are listed in the AXP guide. Everything else is internal. The release (API state) must be set in ADT.

### Limits of one request

| Setting of the service | Default | Over it |
| --- | --- | --- |
| `max_page_size` | 1,000 rows | The result continues in `@odata.nextLink` |
| (fixed) rows of one `$expand` | 20,000 | 400 |
| `max_expand_total`: all `$expand` of one read | 100,000 rows | 400 |
| `max_write_items`: entries in the lists of one write (deep insert, delta) | 10,000 | 413, nothing is written |
| `max_batch_response`: characters of a `$batch` answer | 20,000,000 | No further request runs; the next is answered 413. What ran before stays committed and is in the answer |
| `max_media_size`: one upload | 10 MB | 413 |

### What a write touches

- `PATCH` writes only the columns that changed, so two clients that change different properties do not undo each other. A write that handlers judge is serialised, as with `lock dependent by` in RAP: for a child without `@odata.etag` that has a handler for the event (create, update or delete), the root of its compositions is locked before the row is read, so writes of siblings wait too and a handler sees consistent values. An entity that is no child locks its own row on an update with a handler or a stream check and no `@odata.etag`. A table that is a child of two different parents (two entities) locks a different root through each.
- The content of streams is read only when the write needs it: `PUT`, a body that names the stream or its media type, or an entity with a handler for that event.
- Deleting a parent removes children without delete handlers with one statement per level and parent.

## 6. Request log

Table entity `ZR_ACAPLogConfig`: `scope` USER or ENDPOINT, `value` the user name or the mount path, `logLevel` OFF (default), ERRORS (500 and up), REFUSALS (400 and up) or ALL, `expiresAt` optional. One SELECT per request (one for all parts of a `$batch`). A database error answered with 500 is always written to the log, with the database's text; the client only learns where to look. Entries go to application log object `ZACAP`, subobject `REQUEST`, on the second DB connection, so a rollback of the request does not lose them.

## 7. Blocked or not possible (with the reason)

| What | Why | What ACAP does instead |
| --- | --- | --- |
| Read compositions, associations and ON conditions of a table entity with XCO | XCO does not return the content of table entities (test system, and on the public cloud) | They are declared in the text block. Revisit when XCO supports it |
| Custom CDS annotations | Not allowed in ABAP Cloud | CAP's annotations in the text block (section 2) |
| `AUTHORITY-CHECK OBJECT <variable>` | The statement is invalid in ABAP Cloud. The released `CL_AUTH_CHECK_FOR_BU` takes the object as a variable, but only for users with a business partner | Your own `AUTHORITY-CHECK` statements in an implementation of `ZIF_ACAP_AUTHORITY` (section 2, Who may use what) |
| `cl_osql_test_environment` on table entities | "Entity not found" on the test system | `ZCL_ACAP_MOCK` inserts into the real tables and `discard( )` rolls back. Roadmap: switch to the test double when SAP supports it |
| Decimal and timestamp host variables in a dynamic key | Not accepted in the dynamic WHERE | A character literal; ABAP SQL converts it for the column |
| Table entities as draft tables | Released by SAP, not on the test system | DDIC tables (section 2, Drafts); roadmap |

## 8. Open decisions

- Whether to read the declaration from the CDS model once XCO can (CAP style).
- Where the `LogSwitches` entity is exposed in a real service (administrators only).

## 9. Benchmarks

Test system, server time (`sap-perf-fesrec`), median in ms. One call from a client over the VPN takes about 1 s, mostly connection and logon.

**Small requests**, demo service with 19 entities:

| Request | ms |
| --- | --- |
| An AXP route without ACAP | 24 |
| Service document | 48 |
| `$metadata` with all `UI` annotations | 71 |
| `Projects?$top=20`, with `$expand=*` | 53, 58 |
| `Projects('P1')` | 53 |
| `OpenProjects?$top=20` (condition and calculated fields) | 55 |
| `Files` | 50 |

**Each request reads the declaration again**, which is about 16 ms of these figures. It grows with the number of entities and annotations, so several smaller services answer faster than a very large one.

**Large data set** (10,005 projects, 30,018 tasks):

| Request | ms |
| --- | --- |
| 100 projects, three fields | 56 |
| 1,000 projects: two fields; with `status` and `statusText`; all fields | 92; 106; 144 |
| 20 projects with `$filter`, `$orderby` and `$count` | 66 |
| 20 projects filtered by a field of another entity, with `$count` | 59 |
| 20 projects with `$search` | 57 |
| 20 projects with `Tasks/any(...)` and `$count` | 65 |
| 20 projects sorted by their number of tasks | 102 |
| 1,000 projects with `$expand=Tasks` (3,000 tasks); with only the largest task of each | 191; 136 |
| `$skip=25000` on tasks, 100 rows | 55 |
| Budget and days by status (`$apply`) | 55 |
| Effort by status with `join` over 30,000 tasks | 65 |
| 100 rows filtered by a calculated field, with `$count` | 71 |
| Delta `PATCH` with 500 creates; with 500 updates | 656 to 675; 683 to 753 |
| `DELETE .../$each` of 500 tasks | 1,170 to 1,214 |

**Uploads** (10 MB, sent gzip-compressed so that the network does not count): 96 ms, of which 80 ms are spent before ACAP starts. Uncompressed the transfer over the VPN takes about 39 s, whatever the server does.

**Trees**, ten children for each node, run time of `$apply` without HTTP, best of 3 runs, 100 rows returned:

| Nodes | First level | Three levels | All levels | `ExpandLevels` with 3 nodes | Expand one node | Filter, one hit | Filter, many hits |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1,000 | 19 | 19 | 21 | 40 | 28 | 45 | 57 |
| 10,000 | 48 | 51 | 62 | 141 | 78 | 102 | 183 |
| 50,000 | 158 | 155 | 194 | 457 | 258 | 318 | 583 |

**Drafts**

| Request | Without drafts | With drafts | With 3 own drafts open |
| --- | --- | --- | --- |
| 5 projects, filter and expand of Fiori elements | 34 | 38 to 42 | 51 |
| 30 of 10,005 projects with `$count`, the same filter | 48 | 52 | 88 |
| 30 of 10,005 projects sorted by name | 55 | 51 | 74 |

| Step, project with 500 tasks | ms |
| --- | --- |
| Create the draft with all tasks | 444 (plain create 394 to 425) |
| Edit (copy into the draft tables) | 48 to 57 |
| Change one field | 43 to 51 |
| Save, one change | 79 to 94 |
| Save, all new | 462 |
| Discard | 39 |

With own drafts open, a long list costs more: the database reads active rows and drafts together. It grows with the rows of the table, not with the page.

**Other costs:** the request log at level ALL adds 7 to 9 ms for each request, and nothing when it is off. The figures for drafts and the log are from a smaller service: with one as large as the demo, add a few ms for each request.

## 10. What is checked

| Check | Result |
| --- | --- |
| ABAP Unit, all ACAP classes and the demo | Passed |
| ATC `ABAP_CLOUD_READINESS` on `ZACAP`, `ZACAP_DEMO`, `ZAXP`, `ZAXP_DEMO` | 0 findings |
| Live on the test system | Reads, writes, files, `$batch`, drafts and background actions, with the requests of `showcase.http` |
| Fiori elements | List report, object page, drafts, trees, analytical tables and charts (UI5 1.136 and 1.153) |
| `UI` annotations | Output compared with that of the CAP compiler for the same declarations |
| Security | Request text is never copied into SQL; values are checked against the field type; limits on filter length, depth and `$expand` |
| **Not tried** | BTP and the public cloud; the OASIS conformance tests |

Still for you: set the C1 API state if you need it (section 5), and activate the application log object `ZACAP` if ADT shows it inactive.
