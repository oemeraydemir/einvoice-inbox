/// Detects e-invoice syntaxes and extracts the XML embedded in ZUGFeRD / Factur-X PDFs.
///
/// Uses `dart:io` for zlib, so it runs on Android, iOS and desktop but not on the web.
library einvoice_extract;

export 'src/extractor.dart';
export 'src/format_detection.dart';
export 'src/pdf_embedded_files.dart';
