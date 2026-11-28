# Architecture

```
file / share / folder ──> einvoice_extract ──> XML + format + original bytes
                                   │
                                   ├──> einvoice_consistency  (XML values visible in the PDF text? needs a PDF text extractor)
                                   ├──> engine adapter ──> einvoice_validate (findings)
                                   │        (official KoSIT / EN 16931 artefacts)
                                   └──> einvoice_vault   (original bytes + hash chain + audit export)
```

Rules of the design
1. **Original bytes are the record.** The vault stores and hashes the file as received (the PDF for ZUGFeRD,
   not the extracted XML). The extracted XML is derived data.
2. **No network in the core.** The packages have no HTTP dependency. The reference app is built without the
   INTERNET permission.
3. **Engines are replaceable.** `InvoiceValidator` is an interface; SVRL is the exchange format.
4. **Two implementations of every format.** Dart (product) and Python (reference, `tool/`); golden files
   keep both in agreement.
5. **Storage is an interface.** `VaultStorage` lets an encrypted SQLite adapter (planned) replace the in-memory one.
