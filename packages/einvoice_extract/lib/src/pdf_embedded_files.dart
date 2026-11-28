import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:typed_data';

/// Streams found in a PDF that are marked `/EmbeddedFile`, plus notes about problems.
class EmbeddedFiles {
  const EmbeddedFiles({required this.streams, required this.warnings});

  /// Decoded content of every embedded file stream, in file order.
  final List<Uint8List> streams;

  /// Codes such as `inflate-failed`, `unsupported-filter`, `missing-endstream`, `encrypted`.
  final List<String> warnings;
}

final RegExp _streamKeyword = RegExp(r'stream(\r\n|\n)');

/// Finds embedded file streams in [pdf].
///
/// The algorithm works on the raw bytes (read 1:1 as Latin-1) and mirrors
/// tool/ref_extract.py, which was checked against 88 real PDFs:
///  1. find every `stream` keyword followed by CRLF or LF (not `endstream`),
///  2. the dictionary is the text between the previous `obj` and that keyword,
///  3. keep streams whose dictionary mentions `/EmbeddedFile`,
///  4. data runs up to `endstream` (a direct /Length is not trusted),
///  5. inflate when `/FlateDecode` is present; other filters are reported.
EmbeddedFiles extractEmbeddedFileStreams(Uint8List pdf) {
  final text = latin1.decode(pdf);
  final streams = <Uint8List>[];
  final warnings = <String>[];

  if (text.contains('/Encrypt')) {
    warnings.add('encrypted');
  }

  for (final match in _streamKeyword.allMatches(text)) {
    final keywordStart = match.start;
    if (keywordStart < 3) {
      continue;
    }
    if (text.startsWith('end', keywordStart - 3)) {
      continue;
    }
    final objectStart = text.lastIndexOf('obj', keywordStart - 3);
    if (objectStart < 0) {
      continue;
    }
    final dictionary = text.substring(objectStart + 3, keywordStart);
    if (!dictionary.contains('/EmbeddedFile')) {
      continue;
    }

    final dataStart = match.end;
    final streamEnd = text.indexOf('endstream', dataStart);
    if (streamEnd < 0) {
      warnings.add('missing-endstream');
      continue;
    }
    var dataEnd = streamEnd;
    if (dataEnd - 2 >= dataStart && pdf[dataEnd - 2] == 0x0D && pdf[dataEnd - 1] == 0x0A) {
      dataEnd -= 2;
    } else if (dataEnd - 1 >= dataStart && (pdf[dataEnd - 1] == 0x0A || pdf[dataEnd - 1] == 0x0D)) {
      dataEnd -= 1;
    }

    var data = Uint8List.sublistView(pdf, dataStart, dataEnd);
    if (dictionary.contains('/FlateDecode')) {
      try {
        data = Uint8List.fromList(zlib.decode(data));
      } catch (_) {
        warnings.add('inflate-failed');
        continue;
      }
    } else if (dictionary.contains('/Filter')) {
      warnings.add('unsupported-filter');
      continue;
    }
    streams.add(data);
  }

  return EmbeddedFiles(streams: streams, warnings: warnings);
}
