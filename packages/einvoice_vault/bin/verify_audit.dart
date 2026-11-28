import 'dart:io';

import 'package:einvoice_vault/einvoice_vault.dart';

/// Usage: dart run einvoice_vault:verify_audit <audit.json> [originals_dir]
///
/// Exit code 0 = all checks passed, 1 = verification failed, 2 = usage error.
/// With a directory, every entry's original file is expected under its id.
void main(List<String> args) {
  if (args.isEmpty || args.length > 2) {
    stderr.writeln('Usage: verify_audit <audit.json> [originals_dir]');
    exit(2);
  }
  final file = File(args[0]);
  if (!file.existsSync()) {
    stderr.writeln('File not found: ${args[0]}');
    exit(2);
  }
  final json = file.readAsStringSync();

  Map<String, List<int>>? blobs;
  if (args.length == 2) {
    final dir = Directory(args[1]);
    if (!dir.existsSync()) {
      stderr.writeln('Directory not found: ${args[1]}');
      exit(2);
    }
    blobs = <String, List<int>>{};
    for (final entity in dir.listSync()) {
      if (entity is File) {
        final name = entity.uri.pathSegments.last;
        if (isValidId(name)) {
          blobs[name] = entity.readAsBytesSync();
        }
      }
    }
  }

  final result = AuditExport.verify(json, blobs: blobs, requireBlobs: blobs != null);
  stdout.writeln('Entries: ${result.entryCount}');
  stdout.writeln('Chain head: ${result.head}');
  if (result.ok) {
    stdout.writeln('OK: no problems found.');
    exit(0);
  }
  for (final failure in result.failures) {
    stdout.writeln('FAIL $failure');
  }
  exit(1);
}
