import 'package:xml/xml.dart';

/// Values read from the XML of a CII invoice. A field is null if it is absent or empty.
class CheckValues {
  const CheckValues({this.invoiceNumber, this.vatId, this.iban, this.gross, this.due});

  /// `ExchangedDocument/ID`.
  final String? invoiceNumber;

  /// Seller VAT id (`SpecifiedTaxRegistration/ID` with `schemeID="VA"`); the last one of the seller wins.
  final String? vatId;

  /// `PayeePartyCreditorFinancialAccount/IBANID`.
  final String? iban;

  /// `SpecifiedTradeSettlementHeaderMonetarySummation/GrandTotalAmount`.
  final String? gross;

  /// `SpecifiedTradeSettlementHeaderMonetarySummation/DuePayableAmount`.
  final String? due;
}

/// Reads [CheckValues] from CII [xmlText]. Throws [XmlException] if the text is not well-formed.
CheckValues readCheckValues(String xmlText) {
  final root = XmlDocument.parse(xmlText).rootElement;
  return CheckValues(
    invoiceNumber: _findText(root, <String>['ExchangedDocument', 'ID']),
    vatId: _sellerVatId(root),
    iban: _findText(root, <String>['PayeePartyCreditorFinancialAccount', 'IBANID']),
    gross: _findText(root, <String>[
      'SpecifiedTradeSettlementHeaderMonetarySummation',
      'GrandTotalAmount',
    ]),
    due: _findText(root, <String>[
      'SpecifiedTradeSettlementHeaderMonetarySummation',
      'DuePayableAmount',
    ]),
  );
}

bool _endsWith(List<String> chain, List<String> path) {
  if (chain.length < path.length) {
    return false;
  }
  final offset = chain.length - path.length;
  for (var i = 0; i < path.length; i++) {
    if (chain[offset + i] != path[i]) {
      return false;
    }
  }
  return true;
}

/// First leaf element (document order) whose ancestor chain of local names ends with [path].
String? _findText(XmlElement root, List<String> path) {
  String? walk(XmlElement element, List<String> chain) {
    final next = <String>[...chain, element.name.local];
    if (element.childElements.isEmpty && _endsWith(next, path)) {
      final text = element.innerText.trim();
      if (text.isNotEmpty) {
        return text;
      }
    }
    for (final child in element.childElements) {
      final found = walk(child, next);
      if (found != null) {
        return found;
      }
    }
    return null;
  }

  return walk(root, <String>[]);
}

String? _sellerVatId(XmlElement root) {
  for (final seller in root.descendantElements) {
    if (seller.name.local != 'SellerTradeParty') {
      continue;
    }
    String? result;
    for (final registration in seller.descendantElements) {
      if (registration.name.local != 'SpecifiedTaxRegistration') {
        continue;
      }
      for (final id in registration.childElements) {
        if (id.name.local == 'ID' && id.getAttribute('schemeID') == 'VA') {
          final text = id.innerText.trim();
          if (text.isNotEmpty) {
            result = text;
          }
        }
      }
    }
    return result;
  }
  return null;
}
