import 'dart:convert';
import 'dart:io';

import 'package:einvoice_consistency/einvoice_consistency.dart';
import 'package:test/test.dart';

const Map<String, CheckedField> _fieldByKey = <String, CheckedField>{
  'invoice_number': CheckedField.invoiceNumber,
  'vat_id': CheckedField.vatId,
  'iban': CheckedField.iban,
  'gross': CheckedField.gross,
  'due': CheckedField.due,
};

const Map<String, FieldStatus> _statusByKey = <String, FieldStatus>{
  'visible': FieldStatus.visible,
  'not-visible': FieldStatus.notVisible,
  'not-in-xml': FieldStatus.notInXml,
};

void main() {
  final cases = (jsonDecode(File('test/golden.json').readAsStringSync()) as List<Object?>)
      .cast<Map<String, Object?>>();

  group('golden cases (expected values from tool/ref_consistency.py)', () {
    for (final c in cases) {
      test(c['name']! as String, () {
        final report = checkConsistency(
          xmlText: c['xml']! as String,
          pdfText: c['text']! as String,
        );
        final expected = (c['expect']! as Map<String, Object?>).map(
          (key, value) => MapEntry<CheckedField, FieldStatus>(
            _fieldByKey[key]!,
            _statusByKey[value]!,
          ),
        );
        expect(report.statuses, equals(expected));
      });
    }
  });

  group('amountVariants', () {
    test('spellings', () {
      expect(
        amountVariants('1234.56')..sort(),
        equals(<String>['1 234,56', '1,234.56', '1.234,56', '1234,56', '1234.56']..sort()),
      );
      expect(amountVariants('99.9'), contains('99,90'));
      expect(amountVariants('0099'), contains('99.00'));
    });

    test('rejects other shapes', () {
      expect(amountVariants('abc'), isEmpty);
      expect(amountVariants('1.234'), isEmpty);
      expect(amountVariants('1.2345'), isEmpty);
      expect(amountVariants(''), isEmpty);
    });
  });

  group('report helpers', () {
    ConsistencyReport run(String name) {
      final c = cases.firstWhere((c) => c['name'] == name);
      return checkConsistency(xmlText: c['xml']! as String, pdfText: c['text']! as String);
    }

    test('a consistent invoice needs no attention', () {
      final report = run('consistent-german-format');
      expect(report.needsAttention, isFalse);
      expect(report.paymentRelevantMismatch, isFalse);
    });

    test('a swapped IBAN is a payment relevant mismatch', () {
      final report = run('iban-swapped-in-xml');
      expect(report.notVisible, <CheckedField>[CheckedField.iban]);
      expect(report.paymentRelevantMismatch, isTrue);
    });

    test('a different invoice number needs attention but is not payment relevant', () {
      final report = run('different-invoice-number');
      expect(report.needsAttention, isTrue);
      expect(report.paymentRelevantMismatch, isFalse);
    });
  });
}
