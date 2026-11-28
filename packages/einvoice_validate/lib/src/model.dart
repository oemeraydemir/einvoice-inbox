import 'dart:typed_data';

enum Severity { error, warning, information }

/// One failed assertion or fired report of a validation run.
class Finding {
  const Finding({
    required this.ruleId,
    required this.severity,
    required this.message,
    this.location,
    this.test,
  });

  /// Rule identifier such as `BR-DE-15`. Empty when the report has none.
  final String ruleId;
  final Severity severity;

  /// Message text of the rule, whitespace normalised.
  final String message;

  /// XPath of the offending node, if the engine reports it.
  final String? location;

  /// The assertion expression, if the engine reports it.
  final String? test;
}

/// All findings of one run plus which engine and rule set produced them.
class ValidationReport {
  const ValidationReport({
    required this.findings,
    this.engineName = 'unknown',
    this.rulesetVersion = 'unknown',
  });

  final List<Finding> findings;
  final String engineName;
  final String rulesetVersion;

  List<Finding> get errors =>
      findings.where((f) => f.severity == Severity.error).toList();
  List<Finding> get warnings =>
      findings.where((f) => f.severity == Severity.warning).toList();

  /// True when no finding has severity [Severity.error].
  bool get isValid => errors.isEmpty;
}

/// Implemented by an adapter around a concrete validation engine.
abstract class InvoiceValidator {
  String get engineName;
  String get rulesetVersion;

  /// Validates the XML bytes of one invoice.
  Future<ValidationReport> validate(Uint8List xml);
}
