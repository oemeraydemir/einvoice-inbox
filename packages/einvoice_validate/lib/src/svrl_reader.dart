import 'package:xml/xml.dart';

import 'model.dart';

const String _svrlNamespace = 'http://purl.oclc.org/dsdl/svrl';

/// Reads an SVRL (Schematron Validation Report Language) document.
///
/// Every `failed-assert` and `successful-report` becomes a [Finding].
/// Severity follows the `flag` attribute: fatal and error give [Severity.error],
/// warning gives [Severity.warning], information gives [Severity.information].
/// Without a flag a failed assertion is an error and a successful report a warning.
ValidationReport readSvrl(
  String svrl, {
  String engineName = 'unknown',
  String rulesetVersion = 'unknown',
}) {
  final XmlDocument document;
  try {
    document = XmlDocument.parse(svrl);
  } on XmlException catch (e) {
    throw FormatException('SVRL is not well-formed XML: ${e.message}');
  }

  final findings = <Finding>[];
  for (final element in document.descendantElements) {
    if (element.name.namespaceUri != _svrlNamespace) {
      continue;
    }
    final local = element.name.local;
    if (local != 'failed-assert' && local != 'successful-report') {
      continue;
    }
    findings.add(Finding(
      ruleId: element.getAttribute('id') ?? '',
      severity: _severity(element.getAttribute('flag'), failedAssert: local == 'failed-assert'),
      message: _text(element),
      location: element.getAttribute('location'),
      test: element.getAttribute('test'),
    ));
  }
  return ValidationReport(
    findings: findings,
    engineName: engineName,
    rulesetVersion: rulesetVersion,
  );
}

Severity _severity(String? flag, {required bool failedAssert}) {
  switch (flag?.toLowerCase()) {
    case 'fatal':
    case 'error':
      return Severity.error;
    case 'warning':
      return Severity.warning;
    case 'information':
    case 'info':
      return Severity.information;
    default:
      return failedAssert ? Severity.error : Severity.warning;
  }
}

String _text(XmlElement element) {
  for (final child in element.childElements) {
    if (child.name.namespaceUri == _svrlNamespace && child.name.local == 'text') {
      return child.innerText.replaceAll(RegExp(r'\s+'), ' ').trim();
    }
  }
  return '';
}
