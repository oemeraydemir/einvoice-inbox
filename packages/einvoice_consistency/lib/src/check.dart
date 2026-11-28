import 'values.dart';

/// Result for one checked value.
enum FieldStatus {
  /// The XML value appears in the PDF text.
  visible,

  /// The XML value does not appear in the PDF text. It may be a mismatch or simply not printed.
  notVisible,

  /// The XML has no such value, so there is nothing to compare.
  notInXml,
}

/// The values that are compared.
enum CheckedField { invoiceNumber, vatId, iban, gross, due }

/// Per-field results of [checkConsistency].
class ConsistencyReport {
  const ConsistencyReport(this.statuses);

  final Map<CheckedField, FieldStatus> statuses;

  /// Fields whose XML value was not found in the PDF text.
  List<CheckedField> get notVisible => <CheckedField>[
        for (final entry in statuses.entries)
          if (entry.value == FieldStatus.notVisible) entry.key,
      ];

  /// True if any compared value is missing from the PDF text.
  bool get needsAttention => notVisible.isNotEmpty;

  /// True if a value that decides where the money goes (IBAN, totals) is missing from the PDF text.
  bool get paymentRelevantMismatch => notVisible.any(
        (f) => f == CheckedField.iban || f == CheckedField.gross || f == CheckedField.due,
      );
}

final RegExp _whitespace = RegExp(r'\s+');

String _normalise(String text) => text.replaceAll('\u00a0', ' ').replaceAll('\u202f', ' ');

final RegExp _amountShape = RegExp(r'^-?\d+(\.\d{1,2})?$');

/// Spellings of a 2-decimal amount: `1234.56`, `1234,56`, `1,234.56`, `1.234,56`, `1 234,56`.
/// Amounts with more than two decimals or other shapes give no variants.
List<String> amountVariants(String value) {
  final text = value.trim();
  if (!_amountShape.hasMatch(text)) {
    return <String>[];
  }
  final negative = text.startsWith('-');
  final unsigned = negative ? text.substring(1) : text;
  final parts = unsigned.split('.');
  final whole = BigInt.parse(parts[0]).toString();
  var fraction = parts.length > 1 ? parts[1] : '';
  while (fraction.length < 2) {
    fraction += '0';
  }

  final groups = <String>[];
  for (var end = whole.length; end > 0; end -= 3) {
    final start = end - 3 < 0 ? 0 : end - 3;
    groups.insert(0, whole.substring(start, end));
  }
  final sign = negative ? '-' : '';
  final plain = '$sign$whole.$fraction';
  return <String>{
    plain,
    '$sign$whole,$fraction',
    '$sign${groups.join(',')}.$fraction',
    '$sign${groups.join('.')},$fraction',
    '$sign${groups.join(' ')},$fraction',
  }.toList();
}

bool _isVisible(CheckedField field, String value, String rawText) {
  final text = _normalise(rawText);
  switch (field) {
    case CheckedField.iban:
    case CheckedField.vatId:
      final key = value.replaceAll(_whitespace, '').toUpperCase();
      return text.replaceAll(_whitespace, '').toUpperCase().contains(key);
    case CheckedField.gross:
    case CheckedField.due:
      for (final variant in amountVariants(value)) {
        if (RegExp('(?<![\\d.,])${RegExp.escape(variant)}(?!\\d)').hasMatch(text)) {
          return true;
        }
      }
      return false;
    case CheckedField.invoiceNumber:
      final key = value.replaceAll(_whitespace, '').toLowerCase();
      return text.replaceAll(_whitespace, '').toLowerCase().contains(key);
  }
}

/// Checks whether the key values of the CII invoice in [xmlText] are visible in [pdfText].
///
/// A value that is "not visible" is a warning, not proof of fraud: the PDF may simply not print it.
/// A PDF that shows a different value than the XML always produces "not visible" for that value.
/// Limits: a PDF with hidden text can pass; a scan has no text layer (OCR is not part of this package).
ConsistencyReport checkConsistency({required String xmlText, required String pdfText}) {
  final values = readCheckValues(xmlText);
  final byField = <CheckedField, String?>{
    CheckedField.invoiceNumber: values.invoiceNumber,
    CheckedField.vatId: values.vatId,
    CheckedField.iban: values.iban,
    CheckedField.gross: values.gross,
    CheckedField.due: values.due,
  };
  return ConsistencyReport(<CheckedField, FieldStatus>{
    for (final entry in byField.entries)
      entry.key: entry.value == null
          ? FieldStatus.notInXml
          : (_isVisible(entry.key, entry.value!, pdfText)
              ? FieldStatus.visible
              : FieldStatus.notVisible),
  });
}
