# ACAP: design reference

For contributors: how ACAP works and why.

## 1. What it is
ACAP (ABAP CAP) serves **CDS table entities** (and read-only CDS view entities) as OData v4 on AXP, CAP-like: a text-block declaration plus `before`/`on`/`after` handlers. Package `ZACAP` (sibling of `ZAXP`), demo in its sub-package `ZACAP_DEMO`, software component `ZLOCAL`.

Rules: ABAP for Cloud Development only, released APIs only, ABAP Unit for core classes, ATC `ABAP_CLOUD_READINESS` clean. Check with live calls and timings too, not only unit tests.

## 2. Decisions (binding)
| Topic | Decision |
| --- | --- |
| ADR-001 | The framework never commits; rollback on status 400 and above |
| ADR-002 | CSRF on by default (AXP middleware) |
| ADR-005 | In `$batch` only: `COMMIT WORK` after each successful change set, `ROLLBACK WORK` after a failed one, `Prefer: continue-on-error` honoured |
| Exposure | Table entities only |
| Names of CDS entities | Table entities `ZR_ACAP...` / `ZR_AXP...`, view entities `ZI_...`, PascalCase. DDIC tables only for drafts |
| Drafts | `@odata.draft.enabled` as CAP. Draft rows in DDIC tables (`@odata.draft.table`, one per entity), administrative data in the DDIC table `ZACAP_DRAFT_ADM`; both move to table entities together when the release allows it (roadmap). Reads: `entity-draft-sql` is a `UNION ALL` of active rows and own drafts, used by `ZCL_ACAP_SOURCE`; a user without own drafts gets `active_sql`, without the union. Edit is `INSERT ... FROM ( SELECT ... )` and discard one `DELETE` per table (row by row only with `DISCARD` handlers). Writes: `ZCL_ACAP_DRAFT` holds derived models (`active`, `drafts` with entities `X.drafts`, `activation`), and `ZCL_ACAP_WRITE` runs with one of them. Activation is a deep update with the differences only |
| Exception to ADR-001 | A refused `draftActivate` is rolled back, then its messages are written and committed (`store_pending`) |
| Declaration | A `string_table` text block returned by `zif_acap_service~define`, with CAP annotations. XCO cannot read table-entity content (the test system and public cloud), so keys, compositions, associations and operations stay in the text block. Revisit (CAP-style, read from the CDS model) when XCO can |
| Data access | ACAP reads and writes with ABAP SQL itself; handlers are for custom logic. ETag from a declared field. AXP `etag` middleware off in ACAP's app |
| Annotations | CAP's names, value syntax and defaults (writable unless limited), entity annotations above, field annotations right of the field. Old names are errors that name the new one; unknown ones are errors. ACAP's own only where CAP has none: `@upsert`, `@auth`, `@numberrange`. `$metadata` carries what CAP emits plus value lists, labels, side effects and `Validation` terms. No custom CDS annotations (not allowed in ABAP Cloud) |
| Projection list | `{ a, b as c }` and `excluding { d }` as in CAP. Columns left out are in `entity-hidden`, never in `entity-fields`, so all code that loops over `fields` leaves them out. `ZCL_ACAP_WRITE` copies them from the stored row (PUT, replaced children) and stamps managed ones; a hidden change date is `hidden_changed_at`. New code that builds a row must keep `hidden` in mind |
| Paths, `localized` | An entity with such fields (`entity-view`) is read through a common table expression of `ZCL_ACAP_SOURCE` that has every field as a plain column: use `from( entity )` and `with( statement )` in every new SELECT. Entities without them run the plain statement. `field-missing` names the column that tells a missing target row (JSON `null`). `@texts` was dropped |
| Rows and expressions | Projection `where` and calculated fields (`ZCL_ACAP_CQL` turns CQL into OData text) become part of the common table expression of `ZCL_ACAP_SOURCE`. Paths and counts that a request uses in expressions are added to it as columns `zr_<n>` by `ZCL_ACAP_REACH`, so that `$orderby`, `$compute` and `$apply` only see columns |
| `$search` | `ZCL_ACAP_SEARCH=>condition_over`: all text fields but NUMC, or `@cds.search`, whose paths become sub-selects. The targets' rights are not checked for it: declared on purpose, as path fields |
| `join` in `$apply` | The joined entity becomes columns with the prefix `Alias/`; later steps treat them as own ones. Paths over a collection elsewhere are 400 and point to `join` |
| Requests that stand for others | `ZCL_ACAP_REWRITE` turns `$entity`, `/$filter( )`, `/$each`, `$ref`, `/$value` and `POST` of a media entity, and deltas with options into ordinary calls of the service. `/$each` must never lose its condition: the option names are normalised first, unknown ones are 400 |
| Checks | `@assert.target` and `@assert.unique` are `SELECT`s before the write, one for each check. `@assert` runs after the write, once for each entity and 500 rows (`ZCL_ACAP_ASSERT`): the rows are read through a view with one column for each message, so the database evaluates all of it. ABAP SQL takes no sub-select in a `case`: `exists` is a joined `SELECT DISTINCT` of the link fields. `ZCL_ACAP_WRITE` notes each row it writes (`note_written`), `check_asserts` reads them. In a draft `ZCL_ACAP_DRAFT=>judge` evaluates the whole tree, with paths to the parent led to its draft |
| Authorization | As CAP: undeclared is open. `@requires`, `@auth` and `@restrict` all ask `ZIF_ACAP_AUTHORITY`; without an implementation they refuse. No `CL_AUTH_CHECK_FOR_BU`: it needs business partners, which cannot be assumed |
| Trees | `@hierarchy` as CAP. The tree is an ABAP SQL `HIERARCHY` inside the statement of `$apply` (`ZCL_ACAP_APPLY`): `tree` redirects the association of the table entity to the rows of the request and marks the roots, `relatives` uses `HIERARCHY_ANCESTORS` and `HIERARCHY_DESCENDANTS`, `attach` counts the shown nodes with a running sum. The association of the table entity is `_` and the name of the ACAP association; the model checks that it is there (`has_association` of the meta reader). `+rt` holds the nodes of `ExpandLevels`. Never use `WITH ASSOCIATIONS ( JOIN ... )` in a dynamic `WITH`: kernel dump on the test system. The four properties are virtual fields with `of_tree`. `state-closed` says that the rows hold every ancestor, so that their own keys are enough and the whole tree need not be read |
| Analytical entities | `@Aggregation.ApplySupported` without a record: `ZCL_ACAP_CSDL=>aggregation_terms` derives it from the fields and puts it on the entity set, because Fiori elements ignores the container. `field-aggregate` is the declared method, or `unit` for a currency or unit field; `field-unit` names it on the amount. `ZCL_ACAP_APPLY` carries `unit` along with each column and wraps the aggregate in `case when MIN( unit ) = MAX( unit )`, as CAP does |
| Preview | `ZCL_ACAP_PREVIEW` is a handler of its own, not part of `ZCL_ACAP_SERVICE`, so a system without the route has no preview. `systems` is a required parameter: allowed systems by ID (`*` is all, for the demo), 404 elsewhere, because there is no released check for a productive system. It serves what SAP's preview serves (`flp.html`, `cdm.json`, `Component.js`, `manifest.json`, `i18n.properties`) plus `annotation.xml` with the columns and sections that the declaration lacks (a term in that file would replace the one of `$metadata`) |
| Check in ADT | `ZCL_ACAP_SERVICE` implements `IF_OO_ADT_CLASSRUN`, so every service class has F9 without code of its own: `get_model( )`, then `ZCL_ACAP_CSDL=>metadata( )` for the vocabulary annotations. The declaration stays in the class: in a table it would lose transport, versions and review |
| UI vocabulary | All terms, as CAP. The model only keeps the raw values (`annotations` of service, entity and operation), because it is built for each request. `ZCL_ACAP_VOCABULARY` holds the dictionary of terms and types and checks and translates when `$metadata` or the preview is read. A new term of SAP is one line in `load_definitions` or `load_types` |
| Authorization on paths | A path field is read without the `@auth` or `@restrict` of the other entity, as CAP Node.js; `$filter`, `$orderby`, `$apply` and `$expand` check it. Table in guide.md section 2 |
| Compositions | `Name : Target[]` many, without `[]` one, as associations. A to-one must link the child's whole key |
| 304 | `$metadata` and service document: hash of the text (`ZCL_ACAP_CONDITION=>tag_of_text`). Entities: only when the answer holds nothing but the row (`ZCL_ACAP_READ`) |
| Streams | A `rawstring` field with `@Core.MediaType` is `Edm.Stream`: kept in `entity-streams`, not in `entity-fields`, so it is never selected with a row, filtered or sorted. Raw calls are refused in `$batch`. Downloads are always `attachment` + `nosniff`. `entity-media_stream` names the field of a media entity; `Range` is cut in `SERVICE` |
| Raw content | Bytes from the request to the database: `ZCL_ACAP_BYTES` is a JSON value that holds them and makes base64 only when something reads it as JSON. `ty_call-content` carries it past the parser. The one conversion left is `ZCL_ACAP_DRAFT=>gather` on activation. No piping: the platform hands over the whole body |
| Test data | Framework unit tests use their own table entities `ZR_ACAPTest*` (in `ZACAP`, no rows of their own). The framework depends on nothing in the demo |
| Keys | UUID keys unquoted as in CAP, auto-generated. `@numberrange` draws from an NROB through `ZIF_ACAP_NUMBERS` (`ZCL_ACAP_NUMBERS`) on create, before `before` handlers |
| Query in body | `POST .../$query` and `QUERY` are turned into a GET at the start of `run_call` (`ZCL_ACAP_QUERY_BODY`) |
| Locking | ETag across requests. Within one request a database lock for writes that handlers judge and no ETag guards: the composition root for a child (RAP `lock dependent by`), else the row (`zcl_acap_write->lock`) |
| Async | Exception to ADR-001: `ZCL_ACAP_ASYNC_STORE` commits to queue, begin and finish a job |
| Other services | ACAP has no outbound code: other systems are the application's (service consumption model). Local services are called with `ZCL_ACAP_CLIENT` |
| Transactions | One per request; no savepoint. A failed inner write that had effects refuses the request. Independent LUWs are the application's (service connection) |

## 3. Objects (all `ZCL_ACAP_*` unless noted)
| Object | Role |
| --- | --- |
| `SERVICE` (+ `ZIF_ACAP_SERVICE`, `ZIF_ACAP_EXEC`) | Base class and request entry: `execute` (log, then `run_call`), paths, reads, writes, `$metadata`, `$batch` hook. Subclass redefines `define`, registers handlers |
| `ANNOTATION` | Reads the text: statements (over open brackets), tokens, annotation values flattened to dotted paths, the table of known and former names |
| `PARSER`, `MODEL` (+ `ZIF_ACAP_MODEL`) | Text block to declaration to model (entities, fields, keys, compositions, associations, operations, virtuals, texts, value lists, side effects). `PARSER->filter_text` turns a CAP `where` into `$filter` text. `META_RTTI` reads fields; `META_FAKE` is the in-memory reader for tests |
| `VOCABULARY` | Dictionary of all annotation terms and types; checks and translates them for `$metadata` |
| `URL` (+ `ZIF_ACAP_URL`) | Resource path, query options, parameter aliases |
| `REWRITE`, `CONTROL` | Requests that stand for others; `odata.metadata=none` and `full` |
| `CQL`, `REACH` | CQL expressions of a projection; paths and counts as columns of a query |
| `BYTES` | Raw content as a JSON value |
| `SOURCE` | What an entity is read from: table, or `WITH +e<n>` for paths and localized fields; row type; request language |
| `DRAFT_MODEL` | What drafts add to the model: key `IsActiveEntity`, flags, `SiblingEntity`, administrative data, actions; the derived models. `links_of( )` gives links as declared: use it for metadata |
| `DRAFT` | New, edit, prepare, activate, discard; locks, messages, clean-up |
| `FILTER` | `$filter` to a dynamic ABAP SQL condition; any/all and association paths become sub-selects |
| `READ` | SELECTs, paging, `$expand`, `$count`, virtual and text properties, `$orderby` joins, key literals |
| `APPLY` | `$apply`: one dynamic `WITH`; `statement( )` leaves out queries nothing reads (the database refuses them) |
| `WRITE`, `BODY` | POST, PATCH, PUT, DELETE, deep create/update, ETag, upsert, UUID keys |
| `OPERATION`, `STRUCTURE` | Actions and functions; structured parameters and results |
| `ASSERT` | `@assert`: the SQL of the checks and the rows that fail |
| `BATCH` | `$batch`: multipart and JSON, change sets, references |
| `DELTA` | Delta payloads, applied row by row through `WRITE` |
| `ASYNC_STORE` (+ `ZIF_`, table entity `ZR_ACAPAsyncRequest`), `ASYNC_JOB` | `Prefer: respond-async`: job row, bgPF operation |
| `CLIENT` | In-process calls; counts effects (`touched( )`) and keeps the first failure that `execute` raises |
| `CSDL` | `$metadata` XML and JSON, service document, annotations |
| `JSON`, `MESSAGES`, `ACCESS`, `AUTHORITY`, `CONTEXT` (+ `ZIF_ACAP_HANDLER`, `ZIF_ACAP_AUTHORITY`) | Values, `sap-messages`, `@auth`, what a handler sees |
| `LOG` + `ZR_ACAPLogConfig` + APLO `ZACAP` | Request log, switches per user or endpoint |
| `QUERY`, `SEARCH`, `EXPAND`, `FRAGMENTS`, `CONDITION` | The parts of a read: SELECTs, `$search`, `$expand`, added JSON, ETag and dates |
| `QUERY_BODY`, `MEDIA`, `NUMBERS` (+ `ZIF_ACAP_NUMBERS`) | Query options in a body, upload checks, number ranges |
| `MOCK` | Mock rows for unit tests (stand-in for the test double) |
| `ZR_ACAPTest*` | Unit test table entities `ZR_ACAPTest*` (`Code`, `CodeText`, `Detail`, `Item`, `Memo`, `Note`, `Order`, `Tag`, `Tree`, `Types`); DDIC draft tables `ZACAP_TST_*_D` |

## 4. Request flow
How the HTTP service, services and handlers are linked: diagram in the [README](../README.md#how-it-fits-together).

`execute`: read the log switch (one SELECT; off by default) → `run_call`: version headers → path `$metadata` or service document → `parse_path` → operation, write, or read → `zcl_acap_read` (access check, query options, paging, serialise). It uses `zcl_acap_query` (the SELECTs, conditions, ORDER BY), `zcl_acap_search` (`$search`), `zcl_acap_expand` (`$expand`) and `zcl_acap_fragments` (virtual properties, texts, `$compute` values). Writes: `before` handlers, ABAP SQL, `after`, `sap-messages`, re-read for the response. Errors are `zcx_axp_http_error` (status, code, message, target, details).

## 5. Findings that shape the code
- **Dynamic SQL safety:** names come only from the model; `$filter` is parsed to a tree and rebuilt; values are typed. A dynamic WHERE takes integer literals but not decimal ones: decimal and timestamp values use host variables `@d1..@d4` (decfloat34) and `@u1..@u4` (utclong) for `$filter`; **URL keys** use character literals (`'12.50'`, `'2026-12-31 12:00:00.1234567'`), which ABAP SQL converts. A 32-hex literal works for `raw(16)`. `EXISTS ( SELECT ... )` works in a dynamic WHERE.
- **Literals in a `case` expression** must have the type of the other side, which `$filter` conditions do not need: dates are compared as numbers `yyyymmdd`, time stamps with a typed literal, and emptiness of a date with `extract_year`.
- **Test double:** `cl_osql_test_environment` does not find table entities on the test system ("Entity not found"). Tests use `ZCL_ACAP_MOCK` (insert into the real table, `ROLLBACK WORK` in teardown). Roadmap: switch when SAP supports it.
- **ABAP Cloud limits met:** `AUTHORITY-CHECK OBJECT <variable>` invalid; `cx_sy_illegal_argument` unknown (use `ASSERT`); ABAP Doc must not hold HTML tags or sit before `INTERFACES`/inside a `CONSTANTS BEGIN OF`; test method names at most 30 characters; CDS comments use `//`, reserved CDS names include `label`, `hours`, `level`.
- **Application log:** `save_log_2nd_db_connection` stores a log whatever the request does with its own LUW.
- **OData details:** ETag `W/"<value>"`; property names: alias, else the spelling in the declaration (shared by all entities on the table), else camelCase of the field name (RTTI and XCO give capitals only); nested-expand context URL `Orders(orderId,Items(itemNo,Notes(noteNo)))`; `$batch` `Location` like `/projects/Projects('AN4')`; 4.01 and 4.02 for clients that send `OData-MaxVersion` (no switch); `$key`, an empty `$expand` and the key as path segment work in every version.
- **Performance:** about 24 ms before ACAP starts, 16 ms for reading the declaration (parser and model), the rest for the request; `$expand` cost follows bytes. Table in `guide.md`.

## 6. Live testing
The demo HTTP service has `projects/`, `draft-projects/`, `preview/` and `projects-seed`. The requests of `showcase.http` cover all features. Address, client and credentials belong in a local file outside the repository; never print them, cookies or CSRF tokens. Delete test rows and drafts afterwards; `projects-seed` puts the show data back (it leaves drafts and categories alone). Measure with the response header `sap-perf-fesrec`; for uploads send the body compressed, else only the network is measured.

## 7. Where things are
| Need | Where |
| --- | --- |
| What is built, what is roadmap | `roadmap.md` |
| User guide, declaration syntax, API list, blocked table, benchmarks | `guide.md` |
| Demo explained | `demo.md` |
