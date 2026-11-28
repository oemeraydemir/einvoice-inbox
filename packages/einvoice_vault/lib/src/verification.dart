import 'vault_entry.dart';

/// One problem found while verifying a chain.
class VerificationFailure {
  const VerificationFailure({
    required this.index,
    required this.code,
    required this.message,
  });

  /// Entry index the problem refers to, or -1 for problems of the whole export.
  final int index;

  /// One of: bad-field, bad-index, bad-prev-hash, bad-entry-hash,
  /// blob-missing, blob-size-mismatch, blob-hash-mismatch, bad-export.
  final String code;
  final String message;

  @override
  String toString() => '[$code] entry $index: $message';
}

/// Outcome of a verification run.
class VerificationResult {
  const VerificationResult({
    required this.entryCount,
    required this.head,
    required this.failures,
  });

  final int entryCount;

  /// Hash of the last entry, or [genesisHash] for an empty chain.
  final String head;
  final List<VerificationFailure> failures;

  bool get ok => failures.isEmpty;
}

/// Verifies [entries] in order.
///
/// Each entry must carry the next index, point at the recorded hash of the
/// entry before it, and its own hash must match a recomputation. With [blobs]
/// (entry id to original bytes) the original bytes are checked as well.
/// With [requireBlobs] a missing blob is a failure.
VerificationResult verifyEntries(
  List<VaultEntry> entries, {
  Map<String, List<int>>? blobs,
  bool requireBlobs = false,
}) {
  final failures = <VerificationFailure>[];
  var expectedPrev = genesisHash;

  for (var i = 0; i < entries.length; i++) {
    final entry = entries[i];

    final fieldsOk = isValidId(entry.id) &&
        isUtcTimestamp(entry.receivedAtUtc) &&
        isHex64(entry.sha256Original) &&
        isHex64(entry.prevHash) &&
        isHex64(entry.entryHash) &&
        entry.sizeBytes >= 0 &&
        !entry.mediaType.contains('\n') &&
        !entry.mediaType.contains('\r') &&
        !entry.mediaType.contains('\u0000');
    if (!fieldsOk) {
      failures.add(VerificationFailure(
        index: i,
        code: 'bad-field',
        message: 'A field has an invalid format.',
      ));
      expectedPrev = entry.entryHash;
      continue;
    }

    if (entry.index != i) {
      failures.add(VerificationFailure(
        index: i,
        code: 'bad-index',
        message: 'Expected index $i but found ${entry.index}.',
      ));
    }
    if (entry.prevHash != expectedPrev) {
      failures.add(VerificationFailure(
        index: i,
        code: 'bad-prev-hash',
        message: 'prevHash does not match the entry before.',
      ));
    }
    final recomputed = computeEntryHash(
      index: entry.index,
      id: entry.id,
      receivedAtUtc: entry.receivedAtUtc,
      sha256Original: entry.sha256Original,
      sizeBytes: entry.sizeBytes,
      mediaType: entry.mediaType,
      prevHash: entry.prevHash,
    );
    if (recomputed != entry.entryHash) {
      failures.add(VerificationFailure(
        index: i,
        code: 'bad-entry-hash',
        message: 'entryHash does not match the entry contents.',
      ));
    }

    if (blobs != null) {
      final bytes = blobs[entry.id];
      if (bytes == null) {
        if (requireBlobs) {
          failures.add(VerificationFailure(
            index: i,
            code: 'blob-missing',
            message: 'Original file "${entry.id}" was not provided.',
          ));
        }
      } else {
        if (bytes.length != entry.sizeBytes) {
          failures.add(VerificationFailure(
            index: i,
            code: 'blob-size-mismatch',
            message: 'Original has ${bytes.length} bytes, entry says ${entry.sizeBytes}.',
          ));
        }
        if (sha256Hex(bytes) != entry.sha256Original) {
          failures.add(VerificationFailure(
            index: i,
            code: 'blob-hash-mismatch',
            message: 'Original file does not match its recorded SHA-256.',
          ));
        }
      }
    }

    expectedPrev = entry.entryHash;
  }

  return VerificationResult(
    entryCount: entries.length,
    head: entries.isEmpty ? genesisHash : entries.last.entryHash,
    failures: failures,
  );
}
