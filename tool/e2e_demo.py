#!/usr/bin/env python3
"""End-to-end check of the whole intake algorithm on real PDFs (Python reference):
extract -> hash -> chain -> audit export -> independent verification -> tamper detection.
Usage: e2e_demo.py <corpus_dir>   (see tool/fetch_corpus.sh)"""
import glob, hashlib, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ref_extract as r
import verify_audit as v

def main(corpus):
    entries, blobs, prev, skipped = [], {}, v.GENESIS, 0
    for p in sorted(glob.glob(corpus + "/**/*.pdf", recursive=True)):
        data = open(p, "rb").read()
        got = r.pick_invoice(r.extract_candidates(data)[0])
        if got is None or r.detect(got)[0] not in r.EN16931_SYNTAX:
            skipped += 1; continue
        idx = len(entries)
        eid = f"doc-{idx:04d}"
        e = dict(index=idx, id=eid, receivedAtUtc="2026-11-24T08:00:00Z",
                 sha256Original=v.sha256_hex(data), sizeBytes=len(data),
                 mediaType="application/pdf", prevHash=prev)
        e["entryHash"] = v.entry_hash(e)
        entries.append(e); blobs[eid] = data; prev = e["entryHash"]
    doc = dict(format=v.EXPORT_FORMAT, createdAtUtc="2026-11-24T09:00:00Z", entryCount=len(entries),
               chainHead=prev, entries=entries)
    fails, head = v.verify_export(doc, blobs, True)
    print(f"ingested {len(entries)} real invoices (skipped {skipped} without an EN 16931 XML); verify: {'OK' if not fails else fails}")
    assert not fails
    # tamper 1: flip one byte in one stored original
    victim = "doc-0003"
    mutated = dict(blobs); b = bytearray(mutated[victim]); b[len(b) // 2] ^= 0x01; mutated[victim] = bytes(b)
    f1, _ = v.verify_export(doc, mutated, True)
    print("flip one byte in", victim, "->", f1)
    assert (3, "blob-hash-mismatch") in f1
    # tamper 2: remove one middle entry from the export
    d2 = json.loads(json.dumps(doc)); del d2["entries"][10]
    f2, _ = v.verify_export(d2, None, False)
    print("delete entry 10 ->", sorted(set(c for _, c in f2)))
    assert f2
    # tamper 3: edit an entry and recompute only its own hash (attacker ignores the chain)
    d3 = json.loads(json.dumps(doc)); d3["entries"][5]["mediaType"] = "text/plain"
    d3["entries"][5]["entryHash"] = v.entry_hash(d3["entries"][5])
    f3, _ = v.verify_export(d3, None, False)
    print("edit entry 5 and fix its own hash ->", f3)
    assert f3
    # honest limit: an attacker who rewrites EVERY later entry and the head is not detected without an external anchor
    d4 = json.loads(json.dumps(doc)); prev2 = d4["entries"][4]["entryHash"]
    d4["entries"][5]["mediaType"] = "text/plain"
    for i in range(5, len(d4["entries"])):
        e = d4["entries"][i]; e["prevHash"] = prev2; e["entryHash"] = v.entry_hash(e); prev2 = e["entryHash"]
    d4["chainHead"] = prev2
    f4, _ = v.verify_export(d4, None, False)
    print("full rewrite from entry 5 + new head ->", "NOT detected (needs external anchor of the head)" if not f4 else f4)
    print("original head to anchor externally:", head)

if __name__ == "__main__":
    main(sys.argv[1])
