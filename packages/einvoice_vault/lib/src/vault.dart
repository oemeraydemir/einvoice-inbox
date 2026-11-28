import 'dart:typed_data';

import 'hash_chain.dart';
import 'vault_entry.dart';
import 'verification.dart';

/// Where blobs and chain entries are kept. Implementations (for example an
/// encrypted SQLite adapter) are planned; [InMemoryVaultStorage] is for tests.
abstract class VaultStorage {
  Future<void> putBlob(String id, Uint8List bytes);
  Future<Uint8List?> getBlob(String id);
  Future<void> appendEntry(VaultEntry entry);
  Future<List<VaultEntry>> loadEntries();
}

class InMemoryVaultStorage implements VaultStorage {
  final Map<String, Uint8List> _blobs = <String, Uint8List>{};
  final List<VaultEntry> _entries = <VaultEntry>[];

  @override
  Future<void> putBlob(String id, Uint8List bytes) async {
    _blobs[id] = Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List?> getBlob(String id) async => _blobs[id];

  @override
  Future<void> appendEntry(VaultEntry entry) async {
    _entries.add(entry);
  }

  @override
  Future<List<VaultEntry>> loadEntries() async => List<VaultEntry>.of(_entries);
}

/// Stores original invoices unchanged and keeps the audit chain.
class Vault {
  Vault._(this._storage, this._chain);

  /// Opens a vault and loads existing entries from [storage].
  static Future<Vault> open(VaultStorage storage) async {
    final entries = await storage.loadEntries();
    return Vault._(storage, HashChain(entries));
  }

  final VaultStorage _storage;
  final HashChain _chain;

  HashChain get chain => _chain;

  /// Stores [bytes] unchanged and appends one chain entry.
  Future<VaultEntry> ingest({
    required String id,
    required String receivedAtUtc,
    required Uint8List bytes,
    required String mediaType,
  }) async {
    final entry = _chain.append(
      id: id,
      receivedAtUtc: receivedAtUtc,
      originalBytes: bytes,
      mediaType: mediaType,
    );
    await _storage.putBlob(id, bytes);
    await _storage.appendEntry(entry);
    return entry;
  }

  /// Verifies the chain and compares every stored original with its entry.
  Future<VerificationResult> verifyAll() async {
    final blobs = <String, List<int>>{};
    for (final entry in _chain.entries) {
      final bytes = await _storage.getBlob(entry.id);
      if (bytes != null) {
        blobs[entry.id] = bytes;
      }
    }
    return _chain.verify(blobs: blobs, requireBlobs: true);
  }
}
