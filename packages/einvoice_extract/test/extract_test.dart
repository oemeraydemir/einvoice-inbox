import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:einvoice_extract/einvoice_extract.dart';
import 'package:test/test.dart';

Uint8List _fixture(String name) => File('test/fixtures/$name').readAsBytesSync();

void main() {
  group('detectFormat', () {
    test('UBL XRechnung', () {
      final f = detectFormat(utf8.decode(_fixture('ubl_xrechnung.xml')));
      expect(f.syntax, InvoiceSyntax.ublInvoice);
      expect(f.profile, 'xrechnung');
      expect(f.isXRechnung, isTrue);
      expect(f.isEn16931Syntax, isTrue);
      expect(f.specificationId, contains('xrechnung_3.0'));
    });

    test('CII EN 16931 profile', () {
      final f = detectFormat(utf8.decode(_fixture('cii_en16931.xml')));
      expect(f.syntax, InvoiceSyntax.cii);
      expect(f.profile, 'en16931');
      expect(f.specificationId, 'urn:cen.eu:en16931:2017');
    });

    test('legacy ZUGFeRD 1 and Order-X are not EN 16931 syntaxes', () {
      final legacy = detectFormat('<rsm:CrossIndustryDocument xmlns:rsm="urn:ferd:CrossIndustryDocument:invoice:1p0"/>');
      expect(legacy.syntax, InvoiceSyntax.zugferd1Legacy);
      expect(legacy.isEn16931Syntax, isFalse);
      final orderX = detectFormat('<rsm:SCRDMCCBDACIOMessageStructure xmlns:rsm="urn:x"/>');
      expect(orderX.syntax, InvoiceSyntax.orderX);
    });

    test('unknown root and broken XML never throw', () {
      expect(detectFormat('<note/>').syntax, InvoiceSyntax.unknownXml);
      expect(detectFormat('<Invoice>').syntax, InvoiceSyntax.notXml);
      expect(detectFormat('').syntax, InvoiceSyntax.notXml);
    });

    test('an Invoice root in a foreign namespace is not UBL', () {
      expect(detectFormat('<Invoice xmlns="urn:other"/>').syntax, InvoiceSyntax.unknownXml);
    });
  });

  group('extractInvoice from XML', () {
    test('keeps the original bytes and strips a BOM from the text', () {
      final xml = _fixture('ubl_xrechnung.xml');
      final withBom = Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, ...xml]);
      final result = extractInvoice(withBom);
      expect(result.source, 'xml');
      expect(identical(result.originalBytes, withBom), isTrue);
      expect(result.xmlText.startsWith('<?xml'), isTrue);
      expect(result.format.syntax, InvoiceSyntax.ublInvoice);
    });

    test('rejects text that is not XML', () {
      expect(
        () => extractInvoice(Uint8List.fromList(utf8.encode('hello'))),
        throwsA(isA<ExtractionException>().having((e) => e.code, 'code', 'not-xml')),
      );
    });

    test('rejects broken XML', () {
      expect(
        () => extractInvoice(Uint8List.fromList(utf8.encode('<Invoice>'))),
        throwsA(isA<ExtractionException>().having((e) => e.code, 'code', 'not-xml')),
      );
    });
  });

  group('extractInvoice from PDF (synthetic fixtures)', () {
    test('uncompressed attachment', () {
      final pdf = _fixture('plain.pdf');
      final result = extractInvoice(pdf);
      expect(result.source, 'pdf-embedded');
      expect(identical(result.originalBytes, pdf), isTrue);
      expect(result.format.syntax, InvoiceSyntax.ublInvoice);
      expect(result.xmlBytes, equals(_fixture('ubl_xrechnung.xml')));
    });

    test('Flate compressed attachment', () {
      final result = extractInvoice(_fixture('flate.pdf'));
      expect(result.format.syntax, InvoiceSyntax.cii);
      expect(result.format.profile, 'en16931');
      expect(result.xmlBytes, equals(_fixture('cii_en16931.xml')));
    });

    test('prefers the invoice when another XML file comes first', () {
      final result = extractInvoice(_fixture('two_attachments.pdf'));
      expect(result.format.syntax, InvoiceSyntax.ublInvoice);
    });

    test('PDF without attachment', () {
      expect(
        () => extractInvoice(_fixture('no_attachment.pdf')),
        throwsA(isA<ExtractionException>().having((e) => e.code, 'code', 'no-xml-attachment')),
      );
    });

    test('unsupported filter is reported, not guessed', () {
      expect(
        () => extractInvoice(_fixture('ascii85.pdf')),
        throwsA(isA<ExtractionException>().having((e) => e.message, 'message', contains('unsupported-filter'))),
      );
    });

    test('a truncated file does not crash the scanner', () {
      final pdf = _fixture('flate.pdf');
      final cut = Uint8List.sublistView(pdf, 0, pdf.length ~/ 2);
      expect(() => extractInvoice(cut), throwsA(isA<ExtractionException>()));
    });
  });

  group('real-world corpus (optional)', () {
    // Run with: EINVOICE_CORPUS=/path/to/pdfs dart test
    // Get the files with tool/fetch_corpus.sh. Expected values come from tool/ref_extract.py.
    final corpusDir = Platform.environment['EINVOICE_CORPUS'];
    test(
      'every PDF gives the same result as the Python reference',
      () {
        final expected = (jsonDecode(File('test/corpus_expected.json').readAsStringSync())
                as Map<String, Object?>)
            .cast<String, Map<String, Object?>>();
        var checked = 0;
        for (final entity in Directory(corpusDir!).listSync(recursive: true)) {
          if (entity is! File || !entity.path.toLowerCase().endsWith('.pdf')) {
            continue;
          }
          final name = entity.uri.pathSegments.last;
          final want = expected[name];
          if (want == null) {
            continue;
          }
          checked++;
          final bytes = entity.readAsBytesSync();
          ExtractedInvoice? got;
          try {
            got = extractInvoice(bytes);
          } on ExtractionException {
            got = null;
          }
          expect(got != null, want['found'], reason: name);
          if (got != null) {
            expect(got.format.syntax.name, want['syntax'], reason: name);
            expect(got.format.profile, want['profile'], reason: name);
          }
        }
        expect(checked, greaterThan(0));
      },
      skip: corpusDir == null ? 'Set EINVOICE_CORPUS to run' : false,
    );
  });
}
