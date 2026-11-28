# einvoice_validate

A neutral result model (`Finding`, `ValidationReport`, `InvoiceValidator`) and `readSvrl()` for
SVRL reports. It contains **no validation rules**: engines such as the official KoSIT validator,
a Rust/WASI build or SaxonJS do the checking; this package lets the app store and explain
their results the same way. The engine adapter and a measurement of candidate engines on
Android and iOS are milestone 1 of the project (see docs/ROADMAP.md).
