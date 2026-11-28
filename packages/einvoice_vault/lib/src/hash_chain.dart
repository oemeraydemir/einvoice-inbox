import 'vault_entry.dart';
import 'verification.dart';

/// Append-only list of [VaultEntry] objects linked by hashes.
class HashChain {
  HashChain([List<VaultEntry> entries = const <VaultEntry>[]])
      : _entries = List<VaultEntry>.of(entries);

  final List<VaultEntry> _entries;

  List<VaultEntry> get entries => List<VaultEntry>.unmodifiable(_entries);

  int get length => _entries.length;

  /// Hash of the newest entry, or [genesisHash] when empty.
  String get head => _entries.isEmpty ? genesisHash : _entries.last.entryHash;

  /// Adds one entry for [originalBytes] and returns it.
  ///
  /// [id] may only contain letters, digits, dot, underscore and hyphen.
  /// [receivedAtUtc] must look like `2026-11-24T08:15:00Z`.
  VaultEntry append({
    required String id,
    required String receivedAtUtc,
    required List<int> originalBytes,
    required String mediaType,
  }) {
    if (!isValidId(id)) {
      throw ArgumentError.value(id, 'id', 'Only A-Z a-z 0-9 . _ - (max 128).');
    }
    if (!isUtcTimestamp(receivedAtUtc)) {
      throw ArgumentError.value(
          receivedAtUtc, 'receivedAtUtc', 'Use ISO 8601 UTC, e.g. 2026-11-24T08:15:00Z.');
    }
    if (_entries.any((e) => e.id == id)) {
      throw ArgumentError.value(id, 'id', 'Already used.');
    }
    final index = _entries.length;
    final sha = sha256Hex(originalBytes);
    final prev = head;
    final entry = VaultEntry(
      index: index,
      id: id,
      receivedAtUtc: receivedAtUtc,
      sha256Original: sha,
      sizeBytes: originalBytes.length,
      mediaType: mediaType,
      prevHash: prev,
      entryHash: computeEntryHash(
        index: index,
        id: id,
        receivedAtUtc: receivedAtUtc,
        sha256Original: sha,
        sizeBytes: originalBytes.length,
        mediaType: mediaType,
        prevHash: prev,
      ),
    );
    _entries.add(entry);
    return entry;
  }

  VerificationResult verify({
    Map<String, List<int>>? blobs,
    bool requireBlobs = false,
  }) =>
      verifyEntries(_entries, blobs: blobs, requireBlobs: requireBlobs);
}
