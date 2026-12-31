# ACAP versions

What ACAP was built with and compared to. The next update starts from here.

| What | Version | Source |
| --- | --- | --- |
| Test system, and lowest release supported | SAP S/4HANA 2025 FPS00 on premise: ABAP 8.16, kernel 9.16, the language level of cloud release 2508 | [ABAP Release Mapping](https://help.sap.com/docs/abap-cloud/abap-keywords/abap-release-mapping) |
| ABAP language, read up to | ABAP 9.21 (cloud release 2611). 9.17 to 9.21 come on premise with ABAP 8.24 | [ABAP Release News](https://help.sap.com/docs/abap-cloud/abap-keywords/abap-release-news) |
| SAP's plans, read in | December 2026, without the chapter on AI | [ABAP Cloud Roadmap Information](https://help.sap.com/docs/abap-cross-product/roadmap-info/abap-cloud-roadmap-information) |
| CAP | CAP Node.js `@sap/cds` 10.2.3, `@sap/cds-compiler` 7.2.1 (the latest in December 2026): annotations, `$metadata`, drafts and trees were compared with a running CAP service or the output of its compiler, the rest with the documentation. CAP Java: documentation only | [Release notes](https://cap.cloud.sap/docs/releases/) |
| OData | 4.0, 4.01, and 4.02 as Committee Specification 01 of 20 October 2026 | [4.02](https://docs.oasis-open.org/odata/odata/v4.02/cs01/part1-protocol/odata-v4.02-cs01-part1-protocol.html) |
| SAPUI5 | 1.136 (test system) and 1.153 | |

## Bringing it up to date

1. **ABAP release news:** read every release after the one above.
2. **ABAP roadmap:** read all chapters again. An item leaves the page for a product once it is delivered there, so look for missing ones in the release news.
3. **CAP:** read the release notes and the changelog after the version above. Look for new or changed annotations, OData features, drafts, and changed defaults.
4. **Sort what is relevant** (table below), each with SAP's title, a link and the release.
5. **Change the versions above**, also when nothing was relevant.

| Found | Goes to |
| --- | --- |
| Usable on the lowest release supported | `roadmap.md`, Candidates |
| Newer ABAP that makes existing code simpler | `roadmap.md`, Technical debt |
| Newer ABAP or CDS that makes a new feature possible | `roadmap.md`, With a newer release |
| Something that ACAP waits for was planned or delivered | `roadmap.md`, Waiting for SAP: change or move the row |
| CAP has a feature that ACAP lacks | `feature-matrix.md` as "No" or "Partial", and `roadmap.md`, Candidates, if it is wanted |
| CAP behaves differently than before | `feature-matrix.md`; a candidate if ACAP should follow |
| An incompatible change of ABAP | Check the code at once, before the system is upgraded |

**When the lowest release is raised,** go through "Technical debt" and "With a newer release": what the new release has can be done.
