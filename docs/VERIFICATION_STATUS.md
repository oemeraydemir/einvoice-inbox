# What is verified, and how (updated 2026-11-27)

| Claim | Evidence | Verified by | Not verified |
|---|---|---|---|
| Vault hash format is well defined and reproducible | 3 golden entries, 16 tamper scenarios, independent second verifier (`tool/verify_audit.py`) | Python | Dart execution |
| Whole intake chain works on real data | 66 public sample invoices extracted, chained, exported, verified; 3 tamper types detected; 1 known limit shown (`tool/e2e_demo.py`) | Python | Dart execution |
| PDF XML extraction | 88 public sample PDFs (Mustang corpus): attachment result identical to `pypdf` in 88/88; XML found in 69, none in 19 | Python | encrypted PDFs; non-Flate filters |
| Format detection | 69 extracted XML: 66 CII, 2 ZUGFeRD 1 legacy, 1 Order-X; profile hints plausible | Python | UBL in hybrid PDFs (none in the public corpora) |
| SVRL reading | own fixture, expectations checked against an independent Python parse | Python | SVRL of a real engine |
| "PDF = XML?" check on public sample invoices | Two corpora, 190 CII invoices, more than ten producers (Mustang corpus 66, 59 of them from one generator; ZUGFeRD/corpus 124 from seven producers, incl. "fail" examples). Values from the XML found in the PDF text: invoice number 188/190, VAT id 182/184, IBAN 82/86, gross 186/190, amount due 185/190 (all at least 95%). Examples of real discrepancies in the samples: XML IBAN FR2012... vs PDF DE88200800000970375700 (an unofficial PHP sample), XML IBAN FR20... vs PDF DE20... (a BASIC WL sample), XML gross 963.11 vs PDF 963,12 (MustangBeispiel20221026). Two further IBAN misses are PDFs that simply do not print an IBAN | `tool/ref_consistency.py`, `tool/gen_consistency_golden.py`, `tool/fetch_corpus*.sh` | real-world mail attachments, scans (no text layer), hidden text; samples are test files, not real invoices; the "tamper" simulation detects by construction and says nothing about real attackers |
| Dart code compiles, analyses clean and passes its tests | `dart analyze` clean and 64 tests passing in all four packages (vault 26, consistency 19, validate 5, extract 14; 1 optional corpus test skipped), locally and in the GitHub Actions run of this repository (badge in the README) | Dart SDK, CI | Flutter app (does not exist yet); real devices; the optional corpus job is informational (`continue-on-error`) |
| 82% of official rules are plain XPath 1.0 | static classification of 1,087 asserts | `tool/analyze_schematron.py` | heuristic (regex), UBL only for execution |

Lessons from the first CI runs (fixed before this repository was created): a YAML colon in one workflow line made the workflow invalid,
golden files were stored with CRLF line endings, and shell scripts lacked the executable bit. A `.gitattributes` now keeps fixtures byte-exact.

If a Dart test fails, the Python reference is the specification; fix the Dart code, not the golden file.
