import 'dart:io';

import 'package:einvoice_validate/einvoice_validate.dart';
import 'package:test/test.dart';

void main() {
  final svrl = File('test/fixtures/own_report.svrl.xml').readAsStringSync();

  test('reads findings and maps severities', () {
    final report = readSvrl(svrl, engineName: 'demo', rulesetVersion: '1');
    final byId = <String, Finding>{for (final f in report.findings) f.ruleId: f};

    expect(report.findings.length, 5);
    expect(byId['BR-DE-15']!.severity, Severity.error);
    expect(byId['BR-DE-15']!.location, '/*:Invoice[1]');
    expect(byId['BR-DE-X']!.severity, Severity.warning);
    expect(byId['NO-FLAG']!.severity, Severity.error);
    expect(byId['INFO-1']!.severity, Severity.information);
    expect(byId['REPORT-NOFLAG']!.severity, Severity.warning);
    expect(byId.containsKey('IGNORED'), isFalse);
    expect(report.engineName, 'demo');
  });

  test('normalises whitespace in messages', () {
    final report = readSvrl(svrl);
    final f = report.findings.firstWhere((f) => f.ruleId == 'BR-DE-15');
    expect(f.message, '[BR-DE-15] The element "Buyer reference" must be transmitted.');
  });

  test('isValid is false while an error exists', () {
    expect(readSvrl(svrl).isValid, isFalse);
    expect(readSvrl(svrl).errors.length, 2);
    expect(readSvrl(svrl).warnings.length, 2);
  });

  test('a clean report is valid', () {
    const clean = '<svrl:schematron-output xmlns:svrl="http://purl.oclc.org/dsdl/svrl"/>';
    expect(readSvrl(clean).isValid, isTrue);
    expect(readSvrl(clean).findings, isEmpty);
  });

  test('broken XML raises FormatException', () {
    expect(() => readSvrl('<svrl:x'), throwsFormatException);
  });
}
