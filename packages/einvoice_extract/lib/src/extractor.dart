import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'format_detection.dart';
import 'pdf_embedded_files.dart';

/// Thrown when no XML invoice can be read from the input.
class ExtractionException implements Exception {
  const ExtractionException(this.code, this.message);

  /// `not-xml` or `no-xml-attachment`.
  final String code;
  final String message;

  @override
  String toString() => 'ExtractionException($code): $message';
}

/// An XML invoice together with the unchanged input it came from.
class ExtractedInvoice {
  const ExtractedInvoice({
    required this.originalBytes,
    required this.xmlBytes,
    required this.xmlText,
    required this.format,
    required this.source,
    required this.warnings,
  });

  /// The input exactly as received. Store and hash these bytes, not the XML.
  final Uint8List originalBytes;

  /// The XML bytes (for a PDF: the embedded file after inflating).
  final Uint8List xmlBytes;

  /// [xmlBytes] as text, without a byte order mark.
  final String xmlText;
  final DetectedFormat format;

  /// `xml` or `pdf-embedded`.
  final String source;
  final List<String> warnings;
}

bool _looksLikePdf(Uint8List bytes) {
  final head = bytes.sublist(0, math.min(1024, bytes.length));
  return latin1.decode(head).contains('%PDF-');
}

bool _looksLikeXml(Uint8List bytes) {
  var i = 0;
  if (bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) {
    i = 3;
  }
  while (i < bytes.length && (bytes[i] == 0x20 || bytes[i] == 0x09 || bytes[i] == 0x0D || bytes[i] == 0x0A)) {
    i++;
  }
  return i < bytes.length && bytes[i] == 0x3C;
}

String _decodeXml(Uint8List bytes) {
  final text = utf8.decode(bytes, allowMalformed: true);
  return text.startsWith('\uFEFF') ? text.substring(1) : text;
}

/// Reads an e-invoice from [bytes]: either an XML file or a PDF with embedded XML.
///
/// For a PDF the first XML attachment in an EN 16931 syntax is preferred, then a
/// ZUGFeRD 1.x attachment, then the first XML attachment.
ExtractedInvoice extractInvoice(Uint8List bytes) {
  if (!_looksLikePdf(bytes)) {
    if (!_looksLikeXml(bytes)) {
      throw const ExtractionException('not-xml', 'The input is neither a PDF nor XML.');
    }
    final text = _decodeXml(bytes);
    final format = detectFormat(text);
    if (format.syntax == InvoiceSyntax.notXml) {
      throw const ExtractionException('not-xml', 'The input is not well-formed XML.');
    }
    return ExtractedInvoice(
      originalBytes: bytes,
      xmlBytes: bytes,
      xmlText: text,
      format: format,
      source: 'xml',
      warnings: const <String>[],
    );
  }

  final embedded = extractEmbeddedFileStreams(bytes);
  final candidates = <_Candidate>[];
  for (final stream in embedded.streams) {
    if (_looksLikeXml(stream)) {
      final text = _decodeXml(stream);
      candidates.add(_Candidate(stream, text, detectFormat(text)));
    }
  }

  _Candidate? chosen;
  for (final candidate in candidates) {
    if (candidate.format.isEn16931Syntax) {
      chosen = candidate;
      break;
    }
  }
  if (chosen == null) {
    for (final candidate in candidates) {
      if (candidate.format.syntax == InvoiceSyntax.zugferd1Legacy) {
        chosen = candidate;
        break;
      }
    }
  }
  if (chosen == null && candidates.isNotEmpty) {
    chosen = candidates.first;
  }
  if (chosen == null) {
    throw ExtractionException(
      'no-xml-attachment',
      'The PDF has no embedded XML file (warnings: ${embedded.warnings.join(', ')}).',
    );
  }

  return ExtractedInvoice(
    originalBytes: bytes,
    xmlBytes: chosen.bytes,
    xmlText: chosen.text,
    format: chosen.format,
    source: 'pdf-embedded',
    warnings: embedded.warnings,
  );
}

class _Candidate {
  _Candidate(this.bytes, this.text, this.format);

  final Uint8List bytes;
  final String text;
  final DetectedFormat format;
}
