/// "PDF = XML?" check for hybrid e-invoices (ZUGFeRD / Factur-X, CII syntax).
///
/// In a hybrid invoice the human reads the PDF and the software processes the XML, and nothing forces
/// them to agree. This package takes the few values that matter for payment from the trusted XML and
/// checks whether each one is visible in the PDF text. It does not read PDFs itself: pass the text
/// that a PDF text extractor returned.
library einvoice_consistency;

export 'src/check.dart';
export 'src/values.dart';
