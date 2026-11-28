# Security policy

Please report vulnerabilities privately through GitHub's "Report a vulnerability" (security advisories)
on this repository. Do not open a public issue for security problems.

Scope: the audit chain (`einvoice_vault`), the PDF scanner (`einvoice_extract`) and the SVRL reader
(`einvoice_validate`). Malformed or hostile input must never crash the app or write outside the vault;
reports about this are welcome. Known limits are listed in `docs/THREAT_MODEL.md`.
