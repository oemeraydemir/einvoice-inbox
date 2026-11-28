# Rival / prior-art scan (2026-11-23)

Method: web search plus reading READMEs. Claims below are the projects' own statements, not
independently verified. Status of each repo can change; re-check before submitting.

## Direct overlap with "run the official Schematron artefacts on-device"
| Project | What it is | Licence | Note |
|---|---|---|---|
| Promaris-Service/xrechnung-zugferd-validator | Pure Rust + WASI/wasm32 validator running the original KoSIT and Mustang artefacts. Claims identical findings in 255/255 real invoices vs KoSIT validator 1.6.1. | MIT OR Apache-2.0 (artefacts keep own licences) | Very new (1 commit, 0 stars when read). Benchmarks on 32-64 threads show 1-2.7 GB memory; mobile footprint not stated. |
| rmandera/e-invoice-checker | Browser-only validator: official Schematron compiled to SaxonJS, XSD via libxml2-wasm. Tested against the KoSIT 3.0.2 test suite. | mixed; includes SaxonJS (Saxonica licence) | Not Dart/Flutter. |
| Mustang (Java), KoSIT validator (Java), OpenXRechnungToolbox (Java GUI) | Reference tools | open source | Need a JVM. |
| open-invoice-germany | Self-hosted invoicing, SaxonJS Schematron check in CI | AGPL-3.0 | Node. |

## Dart / Flutter
| COMAPPS `en16931` family on pub.dev | Dart objects for the EN 16931 model with 223 business rules (hand-implemented, generated from the CEN artefacts' rule catalogue); `en16931_xrechnung` adds 61 BR-DE rules; separate packages for UBL, CII, Peppol, Factur-X. | MIT | Published autumn 2026. Peppol package says 53 of 64 rules are checked, 6 cannot be broken by the model, 5 are XML-syntax rules left to the syntax package. |

## Explain / fix layer
kontor-mcp (DE/EN explanations and fix hints, MCP server), rechnungslotse-mcp (hosted), normbill (PHP API with
plain-language fixes), ClearTax (AI-assisted correction), Balsoft.Hive.EInvoice (.NET pre-flight check).

## Consequence
The statement "there is no maintained on-device option" is NOT true any more. A Dart port of a
Schematron engine would duplicate existing work. Any application in this space needs a different
differentiator (users, receiving workflow, mobile footprint, plain-language fixes in several
languages, Flutter integration) and must name these projects in the "Innovation" answer.

## Receiving side (viewers, inboxes) – added 2026-11-24
Per search results and project pages (verify before quoting): Quba (open-source desktop viewer for
Windows, macOS and Linux, works offline), the ELSTER e-invoice viewer (web based), the KoSIT
visualisation (XSLT, desktop), ZUGFeRD-Manager (Java desktop), plus commercial inboxes and
accounting suites. Common pattern: they show and check an invoice; long-term storage, tamper evidence
and encryption are left to the user or to a cloud service. None of them, as far as we found, ships
reusable Dart packages or a mobile-first intake with an exportable, independently verifiable audit file.
This is the gap this project targets; it is a narrower claim than "nothing exists".


## PDF = XML check (hybrid invoices) – added 2026-11-24
The risk is documented: a ZUGFeRD PDF and its XML are not forced to agree, so a changed IBAN in the XML with an
untouched PDF can redirect a payment (ELSTER user forum thread on ZUGFeRD security risks; training slide of a Handwerkskammer
(Dortmund) advising to check IBAN "PDF = XML?"; a tax-adviser blog on XML/PDF deviations).

Tools found (project statements, verify before quoting):
| Project | What it does | Notes |
|---|---|---|
| Palks-Studio/pdf-xml-comparator | Compares values between a PDF and an XML in both directions, generic (no field semantics), local | MIT, Python + Tkinter desktop GUI, 15 commits, 0 stars when read; says it is not a validator; scans not handled |
| sriharifortitude/facturx-check | Checks PDF/A wrapper, XMP metadata and embedded XML agree; one info rule hints if the invoice number is not in the PDF text | Python CLI; metadata focus |
| phax/kaltblut (Java), FranceFactures/factur-x (Java), factur-x (Python) | Detect, extract, validate hybrid invoices | no content comparison stated |
| an Apify actor (ZUGFeRD to JSON) | extraction and conformance report | states that it does NOT compare visible PDF text with the XML |

Conclusion: the idea "compare PDF and XML" is **not new**. What we found missing (Nov 2026): reusable Dart packages that
focus on payment relevant fields (IBAN, totals), classify findings by relevance, run on mobile, and connect to a tamper-evident
local archive and the official validation rules. Our measurement (tool/ref_consistency.py, 66 real invoices) is own work.
Do not describe the comparison as novel in the application.
