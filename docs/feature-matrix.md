# ACAP: OData feature matrix

What ACAP supports of OData 4.0, 4.01, 4.02 and the Data Aggregation extension, checked against the running demo service. ACAP claims no conformance level, and the OASIS test suite has not been run.

**Yes**: works. **Partial**: works with the limit named. **No**: refused (the status is given) or ignored.

## 1. Versions

| Version | Support | Notes |
| --- | --- | --- |
| 4.0 | Yes | The answer to every client that does not ask for more |
| 4.01 | Partial | For a client that sends `OData-MaxVersion: 4.01`. Adds system options without `$` and in any case. Several 4.01 features work without the header (`in`, `divby`, nested `$expand` options, `$compute`) |
| 4.02 (Committee Specification) | Partial | For a client that sends `OData-MaxVersion: 4.02`. `$key` in `$select`, an empty `$expand` and the key as path segment (`Orders/A1`) work without the header too. A key value that starts with `$` or is the name of an operation needs parentheses |

Control information keeps the `@odata.` prefix in all versions. A `$batch` part has its own version: the outer header is not passed on.

4.02 changes that are not supported:

| 4.02 change | What ACAP does |
| --- | --- |
| `matchesPattern` with flags | `matchesPattern` is not supported at all (section 3) |
| Upsert through a to-one navigation, updating a related entity while creating or updating | Associations only set the link (`@odata.bind`). Deep writes work on compositions, to-one and to-many |
| `"@etag": ""` to say "create only" | Ignored, like every `@...` name in a body |
| Referring to an existing entity by its full key in a body | Not offered; use `Nav@odata.bind` or `{"@id"}` |
| Another `$search` syntax (optional) | Not offered |
| Changes to JSON `$batch` | JSON `$batch` follows 4.01 (section 5) |

The list comes from the change tables of the 4.02 specification (read in part); smaller changes there have not been compared.

## 2. Reading

| Feature | Support | Limits |
| --- | --- | --- |
| Service document, `$metadata` (XML and CSDL JSON) | Yes | |
| Collection, single entity, property, `$value`, `$count` | Yes | |
| Navigation in the path (compositions and associations, to-one and to-many) | Yes | |
| Keys: string, integer, GUID, date, decimal, time, timestamp, double, binary | Yes | |
| `$select` | Yes | Also over a path: `$select=Items/product` answers like `$expand=Items($select=product)`. 400 when the same navigation is in `$expand` too |
| `$filter` | Partial | Section 3 |
| `$orderby` | Yes | Properties, paths, `.../$count`, `$compute` names, functions and expressions. `.../$count` cannot be combined with selecting a long text (`STRING`) |
| `$top`, `$skip`, `$count` | Yes | |
| Server-driven paging, `Prefer: odata.maxpagesize` | Yes | |
| `$expand`, including `*`, to-one and to-many | Partial | 5 levels. `*` is every navigation property except those of drafts. 20,000 rows per expand and `max_expand_total` (100,000) per read; `$top` and `$skip` inside `$expand` are applied per parent in the database, so only the rows returned count |
| Options inside `$expand`: `$select`, `$filter`, `$orderby`, `$top`, `$skip`, `$count`, `$compute`, `$search`, `$apply`, `$expand`, `$levels` | Yes | |
| `$expand=.../$count`, `.../$ref` | Yes | |
| `$levels` | Partial | A navigation property that points at its own entity; 5 levels |
| `$compute` | Partial | Section 3. Paths and `Items/$count` can be used in it |
| `$search` | Partial | `AND`, `OR`, `NOT`, `-word`, phrases, parentheses and `*`. All text fields, or those of `@cds.search`, which can also name fields of other entities. A substring scan, not a full-text index |
| `$format` | Partial | On `$metadata`. Data is JSON only (406 for another format) |
| `$skiptoken` | Yes | As issued by ACAP |
| Query options in the request body: `POST .../$query` | Yes | In every version. `text/plain`, `application/x-www-form-urlencoded` or JSON; options in the URL are added. JSON takes `$` options only: function parameters and `@expression` members are 501. A CSRF token is needed, as for any POST |
| The `QUERY` method (same bodies) | Partial | No `OData-MaxVersion` needed. A CSRF token is needed |
| `$apply` | Partial | Section 6 |
| `$ref` as a resource path | Yes | `Orders/$ref`, `Orders(1)/Customer/$ref` |
| `$entity?$id=...`, `/$filter(...)` as a segment, `$it`, parameter aliases (`@p`) | Yes | Aliases not inside `$search` |
| `$all`, `$crossjoin`, `$root` outside trees, `$schemaversion` | No (400 or 404) | Not planned |
| Type cast segments, inheritance | No | |

**Declaration (not OData):** property names take their capitals from the declaration and can be aliased (`field as name`). `as projection on` can expose some of the fields, on writable entities too; what is left out is unknown to the client and kept by PATCH and PUT. The list can hold fields of other entities (`Status.text as statusText`, `Tasks.effort`: one row per task) and calculated fields, and `where` limits the rows (guide.md section 2).

## 3. `$filter` and `$compute`

| Group | Supported | Not supported |
| --- | --- | --- |
| Comparison | `eq ne gt ge lt le`, `in` (also after a function), `and or not`, parentheses, `eq null`/`ne null` (dates and timestamps can be null; texts and numbers are only when they come from another entity that has no row) | `has` (501; there are no enum types) |
| Arithmetic | `add sub mul div divby mod`, negation, also with `Items/$count` | |
| Text | `contains startswith endswith length indexof substring tolower toupper trim concat`; two computed texts can be compared | `matchesPattern` (501: the test system rejects `LIKE_REGEXPR` in SQL built at run time) |
| Date and time | `year month day hour minute second fractionalseconds date time now mindatetime maxdatetime totaloffsetminutes`. `date` and `time` are in UTC | `totalseconds` and duration literals (400; there are no duration properties) |
| Numbers | `round floor ceiling`, halves away from zero | On `Double`/`Single`, values from about 10^17 fail (400) |
| Types | `cast` between numbers, and of dates, times, time stamps, booleans and numbers to text; `isof` for a property | `cast` of floating-point numbers, GUIDs and bytes to text (501); `isof` without a property (400) |
| Other | `case` | `geo.*` (501) |
| Collections and paths | `any`, `all` (nested), to-one paths, `Items/$count`, `Items/$count($filter=...)`, two counts compared | |

## 4. Writing

| Feature | Support | Limits |
| --- | --- | --- |
| Create, PATCH, PUT, DELETE | Yes | Allowed by default; limited per entity with `@readonly` or `@Capabilities` |
| Upsert | Yes | With `@upsert` |
| Number-range keys: `@numberrange` | Yes | One key per entity (character, numc or integer), drawn on create, or on save with `@numberrange.late` (character keys of 10 or more); a key sent by the client is refused (400). Subobjects as the third value; no fiscal years. Not with `@upsert`, nor on a field that links a child to its parent. Numbers can have gaps |
| Deep insert, deep update, cascading delete | Yes | Compositions only, to-many and to-one. At most `max_write_items` entries in the lists of one request (10,000; 413) |
| Writes through navigation (`POST Orders('A')/Items`) | Yes | Compositions; associations are read only (405) |
| Single property: PUT, DELETE, `$value` | Yes | `$value` of a binary property is raw bytes |
| Stream properties (`Edm.Stream`): raw GET, PUT, DELETE | Yes | `@Core.MediaType` on a `rawstring` field. `Range` and `If-Range` (206, 416). Raw bytes from the request to the database, but the whole file is in the server's memory; up to `max_media_size` (10 MB, 413). `mediaReadLink` and `mediaContentType` in the row. Multipart `$batch` refuses them (501), JSON `$batch` takes them |
| Media entities: `@odata.mediaStream` | Yes | `HasStream`; `Files('F1')/$value`, and `POST` of a file when ACAP makes the key. The same limits |
| Upload checks: `@Core.AcceptableMediaTypes`, `@Validation.Maximum`, content signature | Yes | `Core.AcceptableMediaTypes` in `$metadata`; the size limit is not. No virus scan |
| `@odata.bind` (4.0) and `{"@id"}` (4.01) to set a reference | Partial | Associations only, on POST, PATCH and PUT; `null` removes the link. The target must exist (400); with `IsActiveEntity=false` a draft of yours in the same kind of tree. A composition cannot be bound (501) |
| Delta payloads: `PATCH` of a collection (`{"@context":"#$delta","value":[...]}`) and `Nav@delta` inside a `PATCH` | Yes | Rows, `@removed`, `$link`, `$deletedLink`, `return=representation`, `continue-on-error` (not inside `$batch`), also with drafts. The entity must allow what each row does |
| `$ref`: link and unlink | Yes | Associations only; a composition is 405 |
| Update, delete or call an action for a whole collection: `/$each` | Yes | With `/$filter(...)`, `$filter` or `$search`; other options are 400. All or nothing |
| ETag, `If-Match`, `If-None-Match` | Yes | Entities with `@odata.etag`; `$metadata` and the service document always. Collections have no ETag; `*` is answered by existence. No 304 when the answer holds more than the row (fields of other entities, localized, virtual, `$expand`) |
| `If-Unmodified-Since`, `Last-Modified` | Yes | Entities with a field that is `@cds.on.update: $now` |
| `Prefer: return=minimal`/`representation` | Yes | |
| CSRF protection | Yes | `X-CSRF-Token` |

## 5. Protocol, operations and formats

| Feature | Support | Limits |
| --- | --- | --- |
| `$batch`, multipart | Yes | Change sets, `continue-on-error`, `$<Content-ID>` in the URL (not in a body). Up to 1,000 requests; past `max_batch_response` no further one runs (413) |
| `$batch`, JSON | Yes | `atomicityGroup`, `dependsOn` (424 when what it depends on failed), bodies as JSON, text or base64url. Runs one request after the other |
| Actions and functions, bound (entity or collection) and unbound | Yes | Parameters and results of simple types, declared structures, entities and lists of them. Not composable: no path after a function call |
| Asynchronous requests (`Prefer: respond-async`) | Partial | Opt-in per service (`async`), actions and functions, not in `$batch`. 202 with a status URL; `GET` it until 200 (`application/http`, `AsyncResult`), `DELETE` cancels a waiting job or removes the result. Runs through bgPF (`guide.md`) |
| Change tracking, delta links (`odata.track-changes`) | No | Ignored |
| Callbacks | No | |
| `odata.metadata=none` and `full` | Yes | |
| `IEEE754Compatible=true` | Yes | |
| Singletons | Yes | `@odata.singleton`: GET, PATCH and PUT by name; the first row in key order; no row gives 204 (404 for writes and properties). No POST or DELETE of the singleton |
| Enum values: `@assert.range enum { ... }` | Partial | As CAP: the property keeps its base type, writes are limited to the listed values, `$metadata` lists them (`Validation.AllowedValues`). Not an OData `EnumType`, so no `has` |
| Limits and formats: `@assert.range: [min, max]`, `@assert.format` | Yes | Numbers, dates and time stamps; PCRE for texts. 400 with `target`. `Validation.Minimum`, `Maximum` (with `Exclusive`) and `Pattern` in `$metadata`. Own message texts with `.message` |
| `@assert.target`, `@assert.unique` | Yes | 400 and 409. `@assert.unique` is a `SELECT` before the write: strict only with a unique index on the table |
| `@assert: (case when ... then 'message' end)` | Yes | As CAP, with `exists` and paths. 400 `ASSERTION_FAILED` for all errors at once (up to 100 rows); a message in a draft. After the write, before the commit |
| Value help: `@cds.odata.valuelist`, `@Common.ValueList`, `@Common.ValueListWithFixedValues` | Yes | Metadata; the list is read as an ordinary entity set. `@assert.target` checks written values |
| Trees: `@hierarchy` | Yes | As CAP: `Aggregation.RecursiveHierarchy`, `Hierarchy.RecursiveHierarchy` and the four properties. Tried with a Fiori elements tree table (UI5 1.153): expand, collapse, sort, search, filter and object page. With drafts also create, move and delete, in the list report and in an object page. Fiori elements offers no Create or Edit without drafts |
| Analytical tables and charts: `@Aggregation.ApplySupported`, `@Aggregation.default`, `@Measures.ISOCurrency`, `@Measures.Unit` | Yes | No total over different currencies or units. Tried with Fiori elements (UI5 1.153): analytical table with groups, totals, sort, search and filter, a chart, and on an entity with drafts |
| Check of the declaration in ADT | Yes | F9 on the class of the service (`guide.md`, section 1) |
| Fiori elements preview | Yes | `ZCL_ACAP_PREVIEW`, mounted as a route, only on the systems listed in the code (`*` for all): list report and object pages for each entity set, from the `UI` annotations or made from the fields, table type from the annotations (`guide.md`, Fiori elements preview) |
| `UI` vocabulary | Yes | All terms, on entities, fields, associations, operations and parameters, with expressions (`guide.md`, User interface annotations) |
| `Common`, `Core`, `Capabilities`, `HTML5`, `Communication`, `PersonalData`, `Analytics` vocabularies | Yes | The terms that matter for a user interface (`guide.md`, Annotations of other vocabularies) |
| Side effects: `@Common.SideEffects` | Yes | Metadata only, on entities and on actions bound to one entity. A Fiori elements page with drafts reads the targets again when the focus leaves the source fields |
| Drafts: `@odata.draft.enabled` | Yes | As CAP: `IsActiveEntity`, `SiblingEntity`, `DraftAdministrativeData`, `DraftMessages`, `draftEdit`, `draftPrepare`, `draftActivate`, handlers for `<Entity>.drafts`. Tried with Fiori elements (UI5 1.153): create, error messages at the fields, reload, leave and resume, save, discard of an untouched draft, delete. Also with streams, trees and late numbers. Lock and takeover between two users tried in the app. Needs one DDIC table per entity (`@odata.draft.table`). Limits in `guide.md`, Drafts |
| Keyless entity sets | No | OData requires a key for an entity set; declare the fields that are unique together as the key |
| Complex types | Partial | For parameters and results of actions and functions (`type`). Not as properties of an entity: table entities are flat |
| Open types, type definitions | No | Not planned |
| `Accept-Language` | Yes | For `localized` fields: the first language of the header, else the default text |

**Vocabularies in `$metadata`:** UI, Common, Core, Capabilities, Aggregation, Analytics, Hierarchy, Measures, Validation, HTML5, Communication, PersonalData. Each is included when a term of it is used.

## 6. Data Aggregation extension (`$apply`)

Works on every collection, including `Orders('A')/Items` and `/$count`. Steps are chained with `/`.

| Transformation | Support | Example or limit |
| --- | --- | --- |
| `identity`, `filter` | Yes | `filter(quantity gt 1)` |
| `search` | Partial | Before aggregations and limits only |
| `compute` | Yes | `compute(price mul quantity as value)` |
| `aggregate` | Yes | `aggregate(price with sum as total,$count as n)`; `sum min max average countdistinct`; `aggregate(Items/$count as n)`; `price with sum as avgPerDay from day with average` |
| `groupby` | Partial | `groupby((Order/customer,product),aggregate(quantity with sum as q))`; to-one paths only (for to-many ones use `join`); any sequence per group |
| `rollup` | Yes | `rollup($all,a,b)`; several in one `groupby`, at most 30 combinations of levels |
| `topcount bottomcount topsum bottomsum toppercent bottompercent` | Yes | `topcount(3,total)` |
| `orderby`, `top`, `skip` | Yes | `orderby(total desc)/top(3)` |
| `concat` | Yes | `concat(identity,aggregate(quantity with sum as q))` |
| `expand` | Partial | `expand(Items,filter(quantity gt 2))`; on rows that are still entities |
| `join`, `outerjoin` | Yes | `join(Items as I,filter(quantity gt 1))/groupby((customer),aggregate(I/quantity with sum as q))`: one row for each pair |
| `nest`, `addnested` | No (501) | Not planned |
| `ancestors`, `descendants` | Yes | On an entity with `@hierarchy`: `descendants($root/Categories,CategoriesHierarchy,categoryId,filter(categoryId eq 'HW'),1)`; distance and `keep start`. The nodes are a whole entity set or the children of one entity: `$root/Projects('P1')/Steps` |
| `traverse` | Partial | `traverse($root/Categories,CategoriesHierarchy,categoryId,preorder,name desc)`, or `postorder`. No transformations per node (501) |
| `com.sap.vocabularies.Hierarchy.v1.TopLevels` | Yes | What a UI5 tree table sends: `HierarchyNodes`, `HierarchyQualifier`, `NodeProperty`, `Levels`, `ExpandLevels`, `Show` |
| Custom aggregates | Yes | `aggregate(budget)`, `aggregate(budget as b)` for a field with `@Aggregation.default`, and for the currency or unit of an amount. Own properties only, not over a path |
| Custom aggregation methods | No (400) | |
| `Aggregation.ApplySupported` in `$metadata` | Yes | On the entity container, for all entity sets: the transformations above. With `@Aggregation.ApplySupported` also on the entity set, with `GroupableProperties`, `AggregatableProperties` and a `CustomAggregate` per measure |

`$filter`, `$compute`, `$orderby`, `$select`, `$count`, `$top`, `$skip` and paging work on the result.

**How it runs, and its limits**

The whole request is one statement in the database (a `WITH` with one query per step), and only the rows of the answer come back. There is no limit on the rows a step works on.

- A long text (`STRING`) can be returned and searched with `contains`, `startswith` or `endswith`, but not compared, sorted, grouped, counted or passed to another function (400).
- A request has at most 4 date-time values and 4 decimal values in its conditions, all steps and `$filter` together (400).
- `concat` takes 2 to 10 sequences; sequences nest 5 deep; a request has at most 60 queries, which only `concat` and `rollup` inside each other reach (400).
- Without an `orderby`, rows of an aggregation come ordered by the grouped properties, and rows of a `concat` in the order of its sequences.
- Sums and averages of numbers are decimals with 6 places.
- `virtual` properties are not part of the result, and `after` `read` handlers do not run.
- `$search` is not combined with `$apply`: use `search(...)` as the first transformation.
- Trees: a hierarchical step needs rows that are still entities: 400 after an aggregation or `concat`, 501 inside `groupby`. The database works out the tree (ABAP SQL `HIERARCHY`), which needs an association to itself in the table entity (`guide.md`, Trees). `TopLevels` takes the rows it gets as the tree, so a node whose parent was filtered out is a root there; the others know the whole tree.

## 7. Outside OData

**Authorization:** `@requires`, `@auth`, and `@restrict` per row (`guide.md`, Who may use what). **Locks:** beyond the ETag, ACAP only locks within one request (the composition root for child writes that have handlers, else the row); long edit locks are not planned. Plans: `roadmap.md`.

## 8. Services in ABAP code

Not part of the OData protocol; see `guide.md`.

| Feature | Support | Limits |
| --- | --- | --- |
| Call an ACAP service in-process (`ZCL_ACAP_CLIENT`) | Yes | get, create, update, delete, action; same transaction. A failed write that had done anything refuses the whole request. No streams |
| Independent transaction | Partial | Not an ACAP feature: a service connection, for your own ABAP SQL only |
| Undo only part of a transaction (savepoint) | No | No released way found |
| Services of other systems | Not ACAP | Service consumption model in your handler; no remote entity sets |
