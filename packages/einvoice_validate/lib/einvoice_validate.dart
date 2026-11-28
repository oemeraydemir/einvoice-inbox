/// A neutral result model for e-invoice validation and a reader for SVRL reports.
///
/// This package does not contain validation rules. It defines how an engine
/// (the official KoSIT validator, a Rust/WASI build, SaxonJS, ...) reports back,
/// so that the app can store and explain findings regardless of the engine.
library einvoice_validate;

export 'src/model.dart';
export 'src/svrl_reader.dart';
