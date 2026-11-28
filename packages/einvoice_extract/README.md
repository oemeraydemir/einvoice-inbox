# einvoice_extract

Reads an e-invoice that arrived as an XML file or as a ZUGFeRD / Factur-X PDF.

- `extractInvoice(bytes)` returns the XML, the syntax (UBL invoice, UBL credit note, CII, legacy
  ZUGFeRD 1, Order-X), the specification id and a profile hint (xrechnung, extended, basicwl,
  basic, minimum, en16931, peppol). The input bytes are returned unchanged for storage and hashing.
- No PDF library is needed. The scanner mirrors `tool/ref_extract.py`, which was compared with
  `pypdf` on 88 real PDFs (identical attachment results) and found XML in 69 of them
  (the other 19 contain no XML attachment).
- Uses `dart:io` (zlib): Android, iOS, desktop; not the web. Encrypted PDFs and non-Flate filters
  are reported as warnings and are not read.

Not a validator. Pair it with a validation engine (see `einvoice_validate`).
