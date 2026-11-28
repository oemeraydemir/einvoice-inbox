import 'package:xml/xml.dart';

const String _nsUblInvoice = 'urn:oasis:names:specification:ubl:schema:xsd:Invoice-2';
const String _nsUblCreditNote = 'urn:oasis:names:specification:ubl:schema:xsd:CreditNote-2';
const String _nsCii = 'urn:un:unece:uncefact:data:standard:CrossIndustryInvoice:100';

/// Syntax of an XML document, judged from its root element.
enum InvoiceSyntax {
  /// UBL 2.1 `Invoice`.
  ublInvoice,

  /// UBL 2.1 `CreditNote`.
  ublCreditNote,

  /// UN/CEFACT Cross Industry Invoice (XRechnung CII, ZUGFeRD 2.x, Factur-X).
  cii,

  /// ZUGFeRD 1.x (`CrossIndustryDocument`). Not an EN 16931 e-invoice.
  zugferd1Legacy,

  /// Order-X purchase order. Not an invoice.
  orderX,

  /// Well-formed XML with an unknown root element.
  unknownXml,

  /// Not well-formed XML.
  notXml,
}

/// Result of [detectFormat].
class DetectedFormat {
  const DetectedFormat({required this.syntax, this.specificationId, this.profile});

  final InvoiceSyntax syntax;

  /// UBL `CustomizationID` or CII `GuidelineSpecifiedDocumentContextParameter/ID`.
  final String? specificationId;

  /// One of: xrechnung, extended, basicwl, basic, minimum, peppol, en16931, other.
  /// Null when no specification id was found.
  final String? profile;

  /// True for UBL invoice, UBL credit note and CII.
  bool get isEn16931Syntax =>
      syntax == InvoiceSyntax.ublInvoice ||
      syntax == InvoiceSyntax.ublCreditNote ||
      syntax == InvoiceSyntax.cii;

  bool get isXRechnung => profile == 'xrechnung';
}

/// Judges [xmlText] by its root element and specification id. Never throws.
DetectedFormat detectFormat(String xmlText) {
  final XmlDocument document;
  try {
    document = XmlDocument.parse(xmlText);
  } on XmlException {
    return const DetectedFormat(syntax: InvoiceSyntax.notXml);
  }
  final root = document.rootElement;
  final name = root.name.local;
  final namespace = root.name.namespaceUri;

  final InvoiceSyntax syntax;
  if (name == 'Invoice' && namespace == _nsUblInvoice) {
    syntax = InvoiceSyntax.ublInvoice;
  } else if (name == 'CreditNote' && namespace == _nsUblCreditNote) {
    syntax = InvoiceSyntax.ublCreditNote;
  } else if (name == 'CrossIndustryInvoice' && namespace == _nsCii) {
    syntax = InvoiceSyntax.cii;
  } else if (name == 'CrossIndustryDocument') {
    syntax = InvoiceSyntax.zugferd1Legacy;
  } else if (name == 'SCRDMCCBDACIOMessageStructure') {
    syntax = InvoiceSyntax.orderX;
  } else {
    syntax = InvoiceSyntax.unknownXml;
  }

  String? specification;
  if (syntax == InvoiceSyntax.ublInvoice || syntax == InvoiceSyntax.ublCreditNote) {
    for (final element in root.descendantElements) {
      if (element.name.local == 'CustomizationID') {
        final text = element.innerText.trim();
        if (text.isNotEmpty) {
          specification = text;
          break;
        }
      }
    }
  } else if (syntax == InvoiceSyntax.cii) {
    for (final element in root.descendantElements) {
      if (element.name.local == 'GuidelineSpecifiedDocumentContextParameter') {
        for (final child in element.childElements) {
          if (child.name.local == 'ID') {
            final text = child.innerText.trim();
            specification = text.isEmpty ? null : text;
            break;
          }
        }
        break;
      }
    }
  }

  return DetectedFormat(
    syntax: syntax,
    specificationId: specification,
    profile: specification == null ? null : _profileFor(specification),
  );
}

String _profileFor(String specification) {
  final lower = specification.toLowerCase();
  if (lower.contains('xeinkauf.de:kosit:xrechnung')) return 'xrechnung';
  if (lower.contains('urn:factur-x.eu:1p0:extended')) return 'extended';
  if (lower.contains('urn:factur-x.eu:1p0:basicwl')) return 'basicwl';
  if (lower.contains('urn:factur-x.eu:1p0:basic')) return 'basic';
  if (lower.contains('urn:factur-x.eu:1p0:minimum')) return 'minimum';
  if (lower.contains('peppol.eu:2017:poacc:billing')) return 'peppol';
  if (lower == 'urn:cen.eu:en16931:2017') return 'en16931';
  return 'other';
}
