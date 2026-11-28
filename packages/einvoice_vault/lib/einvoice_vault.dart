/// Tamper-evident audit chain for received e-invoices.
///
/// The original invoice bytes are never changed. Each stored invoice gets one
/// chain entry whose hash covers the previous entry, so later changes, removals
/// or re-ordering become detectable. This is tamper-*evident*, not tamper-proof:
/// see docs/THREAT_MODEL.md.
library einvoice_vault;

export 'src/audit_export.dart';
export 'src/hash_chain.dart';
export 'src/vault.dart';
export 'src/vault_entry.dart';
export 'src/verification.dart';
