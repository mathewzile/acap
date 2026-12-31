# ACAP roadmap

What ACAP does not have: open, waiting for SAP, or parked. What it supports, with its limits, is in `feature-matrix.md`; limitations with no plan to change them are only there.

Which releases this is based on, and how to bring it up to date: [versions.md](versions.md). SAP's plans are those of the [ABAP Cloud Roadmap Information](https://help.sap.com/docs/abap-cross-product/roadmap-info/abap-cloud-roadmap-information). It has links for sections only, so each item is named by its title. An item leaves that page for a product once it is delivered there. "BTP" is the ABAP environment, "Public" is S/4HANA Cloud Public Edition, and S/4HANA includes the private edition.

## Candidates

| What | Notes |
| --- | --- |
| Built model kept between requests | Each request reads the declaration again: about 16 ms for the demo with 19 entities. Stored in a DDIC table it would take about 1 ms (measured: 0.5 ms to read 70 KB). Costs a table, and a write during the first `GET` after a change |

## With a newer release

| What | SAP's item | Planned by SAP | Notes |
| --- | --- | --- | --- |
| Strict `@assert.unique` | [CDS Table Entities - Extended Feature Scope](https://help.sap.com/docs/abap-cross-product/roadmap-info/implementation#core-data-services): secondary indexes | BTP 2611, Public 2702, S/4HANA 2027 | Today a `SELECT` before the write, so two requests at the same moment can both pass. To check: whether an index can be unique |
| `$search` that tolerates typing errors and ranks the results | [ASQL support of new HANA SEARCH capabilities](https://help.sap.com/docs/abap-cross-product/roadmap-info/implementation#abap-sql): `SCORE( )` | BTP and Public 2702, S/4HANA 2027 | Today `LIKE` over the searched fields. Changes `ZCL_ACAP_SEARCH` |
| Change history | [CDS Table Entities - Support of New Table Logging](https://help.sap.com/docs/abap-cross-product/roadmap-info/implementation#core-data-services) | BTP and Public 2702, S/4HANA 2027 | Another way than change documents (see "Parked goals"). To check: whether the log can be read in ABAP Cloud |
| Table entities for drafts: the draft tables **and** `ZACAP_DRAFT_ADM` | [Support of CDS Table Entities as Draft Persistence for RAP](https://help.sap.com/docs/abap-cross-product/roadmap-info/built-in-qualities#development-efficiency) | S/4HANA 2027 | One kind of table everywhere. No speed: 500 inserts take 222 ms in a table entity and 237 ms in a DDIC table. Changes the draft tables of each service, the admin table, and `ZCL_ACAP_DRAFT` and `ZCL_ACAP_DRAFT_MODEL` where they name columns. `@odata.draft.table` can name a table entity |

## Waiting for SAP

| What | Needs | SAP's item |
| --- | --- | --- |
| Declaration read from the CDS model (CAP style): keys, compositions, associations | XCO able to read table-entity content (possible neither on the test system nor on the public cloud). Re-run the probe on each release | Not on SAP's roadmap |
| `ZCL_ACAP_MOCK` switched to the ABAP SQL test double | `cl_osql_test_environment` supporting table entities (today "Entity not found" on the test system). Only `ZCL_ACAP_MOCK` changes; the tests stay | Not on SAP's roadmap |
| A `.acap` file instead of the text block in a class (completion, syntax check, no ABAP strings) | ADT, or ADT for VS Code, supporting a custom object type or file type. ABAP Cloud has no file system and a custom repository object type is not possible today. The text block can move into it | Not on SAP's roadmap |
| Event-driven side effects: a Fiori elements page that refreshes when something changes on the server | ABAP Push Channels (APC, the WebSocket endpoint) **and** ABAP Messaging Channels (AMC, which carries the event from the session that changed the data to the open sockets), or an equivalent, released for ABAP Cloud. UI5 listens to nothing else. The syntax will be that of CAP's community plugin `@cap-js-community/websocket` | Not on SAP's roadmap |
| Collaborative drafts: several users in one draft at a time | The same APC and AMC release. UI5 needs `Common.WebSocketBaseURL`, a `ShareAction` in `Common.DraftRoot` and a channel that tells each user what the others type. CAP Node has no built-in support either | Not on SAP's roadmap |
| Translated labels stored in a table entity instead of a DDIC table | The released transport recorder (`CL_BCFG_CD_REUSE_API_FACTORY`) accepting table entities; on the test system it finds none. Only the storage waits: with a DDIC table the feature can be built today, see "Open: translated labels" | [CDS Table Entities - Extended Feature Scope](https://help.sap.com/docs/abap-cross-product/roadmap-info/implementation#core-data-services): transport of the content. BTP 2611, Public 2702, S/4HANA 2027 |

## Open: translated labels

`{i18n>projectName}` as in CAP, in `@title`, `@description` and the `@UI` annotations. `$metadata` has the texts as they are written, in one language. The design below is ready; it is not planned for now.

**Wanted:** readable keys, and one worklist or object to translate all keys. No numbered text symbols, no data elements.

| Way | Readable key | All keys in one place | Released | Checked on the test system |
| --- | --- | --- | --- | --- |
| **Own text table** (service, key, language, text): chosen | Yes | Yes | Yes, plain ABAP SQL: all texts of a language in one read | Not built |
| CDS view entity as a list of texts (`@EndUserText.label` on each field) | Yes, up to 30 characters | Yes | Yes, `XCO_CP_I18N` | Reads English; 70 to 100 ms for each text. View entities only: fields of a table entity are not found |
| Text symbols of a class | No, 3 characters | Yes | Yes, `XCO_CP_I18N` | Reads English, 10 ms for each |
| Message class | No, 3 digits | Yes | Yes, `XCO_CP_I18N` | A message of SAP was not found; own ones not tried |
| Data elements | Yes | No, one object for each text | Yes, `XCO_CP_I18N` | English, German and French work (`KUNNR`), 10 ms for each |
| `CL_DD_DDL_ANNOTATION_SERVICE`, `GET_DDIC_FIELD` | | | **No** | `GET_DDIC_FIELD` ends in a runtime error |

An object type of one's own in ADT is not possible: ABAP Cloud has no released way to define one.

### Design

A translation page for each HTTP service, mounted like the preview. The texts are saved in one **DDIC table**, and every change is recorded in a transport.

```abap
app->subtree( path    = `/translations`
              handler = NEW zcl_acap_translations( ... )->add( service = projects )->add( service = drafts ) ).
```

| Topic | Design |
| --- | --- |
| Developer | Writes `@title: '{i18n>projectName}'` and mounts the page. No list of keys to maintain |
| Page | One row for each key, one column for each language, a filter for missing texts. Keys come from the declarations; keys no longer used are marked |
| Table | One for all services. Key: service, text key, language (type `LANG`); then the text. Not client-dependent, delivery class C, no numbers or UUIDs in the key. On BTP, SAP's app *Maintain Translations* can then use it too (from its documentation, not tried) |
| `$metadata` | Reads all texts of a language with one `SELECT`. Missing text: default language, then the key itself |
| Saving | The user chooses an open transport request. Row and transport entry are saved together or not at all |
| Access | The page writes, so it needs an authorization check, not only the list of systems |

**Why not a table entity:** its rows cannot be recorded in a transport on the test system. Checked with the released `CL_BCFG_CD_REUSE_API_FACTORY`:

| Table | Result |
| --- | --- |
| Table entities `ZR_ACAPDemoStatusText`, `ZR_ACAPDemoProject` | No recorder: same answer as for a table that does not exist |
| DDIC tables `ZACAP_TST_CTXT_D`, `ZACAP_DRAFT_ADM` | Recorder available, transport allowed. Simulated recording of a row (`ZACAP_TST_CTXT_D`): no error |

The API looks the table up in `DD02L`. The delivery class is no way around it: a table entity can be declared as `#CUSTOMIZING_DATA`, but the lookup comes first. `MBC_CP_API`, also released, uses the same lookup and is made for RAP. When a newer release accepts table entities, the table can be converted.

To settle when it is built:

- Recording into a real request and importing it in another system. The simulation may skip its checks where recording is not mandatory.
- The table is not client-dependent, so the client must allow cross-client changes. The tables checked are client-dependent.
- `Vary: Accept-Language` on `$metadata`.

## Technical debt

Code that newer ABAP makes simpler. Each row raises the lowest release ACAP runs on, so none is done while S/4HANA 2025 is supported. The numbers include test classes.

| Refactoring | SAP's item | Available | Size |
| --- | --- | --- | --- |
| Conditions without `= abap_true`: `IF is_last.` | [Data Objects as Relational Expressions](https://help.sap.com/docs/abap-cloud/abap-keywords/news-for-abap-release-9-19) | Cloud 2605, on premise ABAP 8.24 | Part of 979 places; the others are assignments and parameters |
| No `xsdbool( )`: `is_last = ( a = b ).` | [Boolean Value Expressions](https://help.sap.com/docs/abap-cloud/abap-keywords/news-for-abap-release-9-21) ([examples](https://github.com/SAP-samples/abap-cheat-sheets/blob/main/37_Logical_Expressions_and_Functions.md#boolean-value-expressions)) | Cloud 2611, on premise ABAP 8.24 | 321 places |
| The Boolean type instead of `abap_bool` | [New ABAP Boolean Datatype B](https://help.sap.com/docs/abap-cross-product/roadmap-info/implementation#abap) | BTP and Public 2702, S/4HANA 2027 | 238 places. Besides, columns of this type have to become `Edm.Boolean` in `$metadata` |
| Typed access to rows of any table entity | [Typing Generic Structures](https://help.sap.com/docs/abap-cloud/abap-keywords/news-for-abap-release-9-20): `TYPE ANY STRUCTURE CONTAINING` | Cloud 2608, on premise ABAP 8.24 (S/4HANA 2027) | Some of 113 `ASSIGN COMPONENT`: only where the field names are fixed |

The stand-in `ZCL_ACAP_MOCK` is in "Waiting for SAP", the draft tables in "With a newer release".

## Parked goals

- Change documents (a change history in the SAP standard tables, as RAP writes it). A change document object does not take a table entity on the test system, only a classic table or structure. To settle when resumed: the cost of bulk writes, and writing in the background (bgPF), which is what RAP's `changedocuments master asynchronous` does. SAP's item [Change Documents for RAP BOs](https://help.sap.com/docs/abap-cross-product/roadmap-info/reuse-services-and-libraries#reuse-services-portfolio) (BTP and Public 2702) is for RAP only.
- OData delta tokens and change tracking (`Prefer: odata.track-changes`, `@odata.deltaLink`, for clients that keep a copy of the data; not a change history). A client can ask for changes with `$filter` on a change date, such as `$filter=changedAt gt 2027-01-01T00:00:00Z`; deleted rows do not show up that way.
- Parallel processing of atomicity groups in a JSON `$batch`, as CAP does for read-only groups. Low priority; it conflicts with `continue-on-error`.
