import 'dart:convert';

import 'hash_chain.dart';
import 'vault_entry.dart';
import 'verification.dart';

/// Identifier of the export file format.
const String auditExportFormat = 'einvoice-vault-audit/v1';

/// Builds and checks the audit file that can be handed to a tax adviser or auditor.
class AuditExport {
  const AuditExport._();

  /// JSON text for [chain]. [createdAtUtc] is stored as given.
  static String build(HashChain chain, {required String createdAtUtc}) {
    final document = <String, Object>{
      'format': auditExportFormat,
      'createdAtUtc': createdAtUtc,
      'entryCount': chain.length,
      'chainHead': chain.head,
      'entries': chain.entries.map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(document);
  }

  /// Checks an export. With [blobs] the original files are checked as well.
  static VerificationResult verify(
    String json, {
    Map<String, List<int>>? blobs,
    bool requireBlobs = false,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (e) {
      return _bad('Not valid JSON: ${e.message}');
    }
    if (decoded is! Map<String, Object?>) {
      return _bad('Top level must be an object.');
    }
    if (decoded['format'] != auditExportFormat) {
      return _bad('Unknown format "${decoded['format']}".');
    }
    final rawEntries = decoded['entries'];
    if (rawEntries is! List<Object?>) {
      return _bad('"entries" must be a list.');
    }
    final entries = <VaultEntry>[];
    try {
      for (final raw in rawEntries) {
        if (raw is! Map<String, Object?>) {
          return _bad('Every entry must be an object.');
        }
        entries.add(VaultEntry.fromJson(raw));
      }
    } on FormatException catch (e) {
      return _bad(e.message);
    }

    final result = verifyEntries(entries, blobs: blobs, requireBlobs: requireBlobs);
    final failures = List<VerificationFailure>.of(result.failures);
    if (decoded['entryCount'] != entries.length) {
      failures.add(const VerificationFailure(
        index: -1,
        code: 'bad-export',
        message: 'entryCount does not match the number of entries.',
      ));
    }
    if (decoded['chainHead'] != result.head) {
      failures.add(const VerificationFailure(
        index: -1,
        code: 'bad-export',
        message: 'chainHead does not match the newest entry.',
      ));
    }
    return VerificationResult(
      entryCount: entries.length,
      head: result.head,
      failures: failures,
    );
  }

  static VerificationResult _bad(String message) => VerificationResult(
        entryCount: 0,
        head: genesisHash,
        failures: <VerificationFailure>[
          VerificationFailure(index: -1, code: 'bad-export', message: message),
        ],
      );
}
