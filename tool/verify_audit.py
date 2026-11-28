#!/usr/bin/env python3
"""Independent second verifier for einvoice-vault audit exports (format einvoice-vault-audit/v1).

Written separately from the Dart implementation on purpose: if both agree on the golden
vectors and on tamper scenarios, the on-disk format is implementation independent.

Usage: verify_audit.py audit.json [originals_dir]
"""
import hashlib, json, os, re, sys

FORMAT = "einvoice-vault/v1"
EXPORT_FORMAT = "einvoice-vault-audit/v1"
GENESIS = "0" * 64
HEX64 = re.compile(r"^[0-9a-f]{64}$")
ID = re.compile(r"^[A-Za-z0-9._-]{1,128}$")
UTC = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,9})?Z$")

def sha256_hex(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()

def entry_hash(e) -> str:
    fields = [FORMAT, str(e["index"]), e["id"], e["receivedAtUtc"], e["sha256Original"],
              str(e["sizeBytes"]), e["mediaType"], e["prevHash"]]
    for f in fields:
        if "\n" in f or "\r" in f or "\x00" in f:
            raise ValueError("bad character")
    return sha256_hex("\n".join(fields).encode("utf-8"))

def fields_ok(e) -> bool:
    mt = e["mediaType"]
    return (ID.match(e["id"]) is not None and e["id"] not in (".", "..")
            and UTC.match(e["receivedAtUtc"]) is not None
            and all(HEX64.match(e[k]) for k in ("sha256Original", "prevHash", "entryHash"))
            and e["sizeBytes"] >= 0 and not any(c in mt for c in ("\n", "\r", "\x00")))

def verify_entries(entries, blobs=None, require_blobs=False):
    failures, expected_prev = [], GENESIS
    for i, e in enumerate(entries):
        if not fields_ok(e):
            failures.append((i, "bad-field"))
            expected_prev = e["entryHash"]
            continue
        if e["index"] != i: failures.append((i, "bad-index"))
        if e["prevHash"] != expected_prev: failures.append((i, "bad-prev-hash"))
        if entry_hash(e) != e["entryHash"]: failures.append((i, "bad-entry-hash"))
        if blobs is not None:
            b = blobs.get(e["id"])
            if b is None:
                if require_blobs: failures.append((i, "blob-missing"))
            else:
                if len(b) != e["sizeBytes"]: failures.append((i, "blob-size-mismatch"))
                if sha256_hex(b) != e["sha256Original"]: failures.append((i, "blob-hash-mismatch"))
        expected_prev = e["entryHash"]
    head = entries[-1]["entryHash"] if entries else GENESIS
    return failures, head

def verify_export(doc, blobs=None, require_blobs=False):
    if doc.get("format") != EXPORT_FORMAT:
        return [(-1, "bad-export")], GENESIS
    failures, head = verify_entries(doc["entries"], blobs, require_blobs)
    if doc.get("entryCount") != len(doc["entries"]): failures.append((-1, "bad-export"))
    if doc.get("chainHead") != head: failures.append((-1, "bad-export"))
    return failures, head

if __name__ == "__main__":
    if not 2 <= len(sys.argv) <= 3:
        print(__doc__); sys.exit(2)
    doc = json.load(open(sys.argv[1], encoding="utf-8"))
    blobs = None
    if len(sys.argv) == 3:
        blobs = {n: open(os.path.join(sys.argv[2], n), "rb").read()
                 for n in os.listdir(sys.argv[2]) if ID.match(n)}
    fails, head = verify_export(doc, blobs, blobs is not None)
    print("entries:", len(doc["entries"]), "head:", head)
    for f in fails: print("FAIL", f)
    print("OK" if not fails else "FAILED")
    sys.exit(0 if not fails else 1)
