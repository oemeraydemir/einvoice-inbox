# einvoice_consistency

"PDF = XML?" for hybrid e-invoices (ZUGFeRD / Factur-X, CII). The human reads the PDF, the software
processes the XML, and nothing forces the two to agree. This package takes the values that decide where
the money goes (IBAN, totals) plus invoice number and seller VAT id **from the XML** and checks whether each is
visible in the PDF text.

Why membership instead of extraction: parsing amounts out of free-flowing PDF text is error-prone (layouts, totals and sub-totals, many number formats). Looking for a *known* value is
much easier. Measured with the Python reference on 190 public sample invoices from more than ten producers (`tool/ref_consistency.py`): invoice number 188/190 found in the PDF text, VAT id 182/184, IBAN 82/86, gross total 186/190, amount due 185/190. The misses include real discrepancies in the samples (for example two IBAN differences between XML and PDF) and PDFs that do not print an IBAN. These are test files, not real mail attachments.

Limits (see `docs/THREAT_MODEL.md`): hidden text in the PDF can fool the check; scans have no text layer; "not visible"
may only mean "not printed"; an attacker who changes PDF and XML consistently is not detected.

The package does not read PDFs. Pass in the text from a PDF text extractor (planned adapter: a PDFium based one).

## Prior art
Comparing PDF and XML is not new (for example the Python desktop tool `pdf-xml-comparator`, MIT). This package differs by
being a reusable Dart library, by concentrating on payment-relevant fields with a severity (`paymentRelevantMismatch`), and by being
designed to run on mobile next to a tamper-evident archive. See `docs/RIVALS.md`.
