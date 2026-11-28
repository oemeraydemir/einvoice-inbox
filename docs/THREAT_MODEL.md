# Threat model (v0.1)

What the hash chain gives: after an entry is written, changing it, deleting an earlier entry, re-ordering
entries or changing a stored original is detectable by anyone holding the audit export and the originals
(`bin/verify_audit.dart`, or the independent `tool/verify_audit.py`).

Measured on 66 real invoices (`tool/e2e_demo.py`):
- flipping one byte of one stored original: detected (`blob-hash-mismatch`);
- deleting an entry in the middle: detected;
- editing an entry and recomputing only its own hash: detected (next entry no longer matches);
- **rewriting every later entry and the chain head: NOT detected.**

The last point is a property of every hash chain without an outside witness. Mitigation: keep the chain head
(64 characters) somewhere the owner cannot silently change: print it, send it to the tax adviser by e-mail,
or (later, optional) obtain a timestamp from a time-stamp authority. A qualified timestamp or signature is
not provided; this is not a legally certified archive.

Not implemented yet: encryption at rest, key handling in the platform key store, protection against a
compromised device, authenticated export. Input handling: ids are restricted to `[A-Za-z0-9._-]` (no path
traversal), timestamps must be UTC, hostile or truncated PDFs must not throw out of the scanner
(only `ExtractionException`).


## PDF = XML check (`einvoice_consistency`)
Detects: the XML names an IBAN, total, invoice number or VAT id that the PDF text does not show (swapped IBAN, changed amount,
software bug, wrong conversion). Measured on 190 public sample invoices from more than ten producers: 95-99% of XML values are found in the PDF text (IBAN: 82 of 86). Some misses are real discrepancies in the samples, some are values the PDF does not print. Real-world false-alert rates on actual mail attachments are unknown.

Does not detect: (1) an attacker who changes PDF and XML consistently; (2) **hidden text**: an attacker can put the fraudulent IBAN
into the PDF as invisible or off-page text, so a text-only check passes while the visible page shows the real IBAN (mitigation planned:
render-based comparison and text-visibility checks); (3) scanned PDFs without a text layer (OCR is not part of the package);
(4) a legitimate invoice that simply does not print a value ("not visible" is a warning, not proof).
