import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Identifier of the chain format. It is part of every hashed payload.
const String chainFormat = 'einvoice-vault/v1';

/// `prevHash` of the first entry.
const String genesisHash =
    '0000000000000000000000000000000000000000000000000000000000000000';

final RegExp _hex64 = RegExp(r'^[0-9a-f]{64}$');
final RegExp _idPattern = RegExp(r'^[A-Za-z0-9._-]{1,128}$');
final RegExp _utcPattern =
    RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,9})?Z$');

/// Lower-case hex SHA-256 of [bytes].
String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

/// True if [value] is a 64 character lower-case hex string.
bool isHex64(String value) => _hex64.hasMatch(value);

/// True if [id] is safe to use as an entry id and as a file name.
bool isValidId(String id) => _idPattern.hasMatch(id) && id != '.' && id != '..';

/// True if [value] is an ISO 8601 UTC timestamp such as `2026-11-24T08:15:00Z`.
bool isUtcTimestamp(String value) => _utcPattern.hasMatch(value);

/// Text that is hashed for one entry. Fields are joined by line feeds.
String canonicalPayload({
  required int index,
  required String id,
  required String receivedAtUtc,
  required String sha256Original,
  required int sizeBytes,
  required String mediaType,
  required String prevHash,
}) {
  final fields = <String>[
    chainFormat,
    '$index',
    id,
    receivedAtUtc,
    sha256Original,
    '$sizeBytes',
    mediaType,
    prevHash,
  ];
  for (final field in fields) {
    if (field.contains('\n') || field.contains('\r') || field.contains('\u0000')) {
      throw ArgumentError('Entry fields must not contain line breaks or NUL.');
    }
  }
  return fields.join('\n');
}

/// Hash of one entry: SHA-256 over the UTF-8 bytes of [canonicalPayload].
String computeEntryHash({
  required int index,
  required String id,
  required String receivedAtUtc,
  required String sha256Original,
  required int sizeBytes,
  required String mediaType,
  required String prevHash,
}) {
  final payload = canonicalPayload(
    index: index,
    id: id,
    receivedAtUtc: receivedAtUtc,
    sha256Original: sha256Original,
    sizeBytes: sizeBytes,
    mediaType: mediaType,
    prevHash: prevHash,
  );
  return sha256Hex(utf8.encode(payload));
}

/// One record in the chain.
class VaultEntry {
  const VaultEntry({
    required this.index,
    required this.id,
    required this.receivedAtUtc,
    required this.sha256Original,
    required this.sizeBytes,
    required this.mediaType,
    required this.prevHash,
    required this.entryHash,
  });

  /// Reads an entry from decoded JSON. Throws [FormatException] on wrong types.
  factory VaultEntry.fromJson(Map<String, Object?> json) {
    T field<T>(String name) {
      final value = json[name];
      if (value is T) {
        return value;
      }
      throw FormatException('Entry field "$name" is missing or has the wrong type.');
    }

    return VaultEntry(
      index: field<int>('index'),
      id: field<String>('id'),
      receivedAtUtc: field<String>('receivedAtUtc'),
      sha256Original: field<String>('sha256Original'),
      sizeBytes: field<int>('sizeBytes'),
      mediaType: field<String>('mediaType'),
      prevHash: field<String>('prevHash'),
      entryHash: field<String>('entryHash'),
    );
  }

  final int index;
  final String id;
  final String receivedAtUtc;
  final String sha256Original;
  final int sizeBytes;
  final String mediaType;
  final String prevHash;
  final String entryHash;

  Map<String, Object> toJson() => <String, Object>{
        'index': index,
        'id': id,
        'receivedAtUtc': receivedAtUtc,
        'sha256Original': sha256Original,
        'sizeBytes': sizeBytes,
        'mediaType': mediaType,
        'prevHash': prevHash,
        'entryHash': entryHash,
      };
}
