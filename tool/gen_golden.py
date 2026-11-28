#!/usr/bin/env python3
"""Generates packages/einvoice_vault/test/golden.json: golden hashes plus tamper scenarios.
The Dart tests must reproduce every value. Run from the repository root; CI re-runs this
script and fails if the committed file changes."""
import base64, copy, json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import verify_audit as v

INPUTS = [
    dict(id="inv-0001", receivedAtUtc="2026-11-24T08:15:00Z", mediaType="application/xml",
         data=b'<Invoice xmlns="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2"/>'),
    dict(id="inv-0002", receivedAtUtc="2026-11-24T09:30:15.250Z", mediaType="application/pdf",
         data=b"%PDF-1.7 demo"),
    dict(id="inv-0003", receivedAtUtc="2026-11-25T07:00:00Z", mediaType="application/xml",
         data="Rechnung \u00e4\u00f6\u00fc \u20ac".encode("utf-8")),
]

def build_entries():
    entries, prev = [], v.GENESIS
    for i, inp in enumerate(INPUTS):
        e = dict(index=i, id=inp["id"], receivedAtUtc=inp["receivedAtUtc"],
                 sha256Original=v.sha256_hex(inp["data"]), sizeBytes=len(inp["data"]),
                 mediaType=inp["mediaType"], prevHash=prev)
        e["entryHash"] = v.entry_hash(e)
        entries.append(e); prev = e["entryHash"]
    return entries

def export_doc(entries):
    return dict(format=v.EXPORT_FORMAT, createdAtUtc="2026-11-25T08:00:00Z",
                entryCount=len(entries), chainHead=entries[-1]["entryHash"], entries=entries)

def apply_ops(doc, ops):
    d = copy.deepcopy(doc)
    for op in ops:
        k = op["op"]
        if k == "set": d["entries"][op["entry"]][op["field"]] = op["value"]
        elif k == "delete": del d["entries"][op["entry"]]
        elif k == "swap": d["entries"][op["a"]], d["entries"][op["b"]] = d["entries"][op["b"]], d["entries"][op["a"]]
        elif k == "top": d[op["field"]] = op["value"]
        else: raise ValueError(k)
    return d

BLOBS = {i["id"]: i["data"] for i in INPUTS}
def scenarios():
    S = [
        dict(name="clean", ops=[]),
        dict(name="change-id", ops=[dict(op="set", entry=1, field="id", value="inv-9999")]),
        dict(name="change-size", ops=[dict(op="set", entry=1, field="sizeBytes", value=14)]),
        dict(name="change-media-type", ops=[dict(op="set", entry=2, field="mediaType", value="text/plain")]),
        dict(name="delete-middle", ops=[dict(op="delete", entry=1)]),
        dict(name="delete-last-keep-head", ops=[dict(op="delete", entry=2)]),
        dict(name="swap-first-two", ops=[dict(op="swap", a=0, b=1)]),
        dict(name="bad-timestamp", ops=[dict(op="set", entry=0, field="receivedAtUtc", value="2026-11-24 08:15:00")]),
        dict(name="uppercase-hash", ops=[dict(op="set", entry=0, field="entryHash", value="A" * 64)]),
        dict(name="path-traversal-id", ops=[dict(op="set", entry=0, field="id", value="../evil")]),
        dict(name="wrong-head", ops=[dict(op="top", field="chainHead", value="1" * 64)]),
        dict(name="wrong-count", ops=[dict(op="top", field="entryCount", value=7)]),
        dict(name="blob-changed", ops=[], blobOverride={"inv-0002": base64.b64encode(b"%PDF-1.7 demX").decode()}, requireBlobs=True),
        dict(name="blob-truncated", ops=[], blobOverride={"inv-0003": base64.b64encode(b"short").decode()}, requireBlobs=True),
        dict(name="blob-missing", ops=[], blobOverride={"inv-0001": None}, requireBlobs=True),
        dict(name="blob-missing-not-required", ops=[], blobOverride={"inv-0001": None}, requireBlobs=False),
    ]
    return S

def main():
    entries = build_entries()
    doc = export_doc(entries)
    out = dict(
        inputs=[dict(id=i["id"], receivedAtUtc=i["receivedAtUtc"], mediaType=i["mediaType"],
                     bytesBase64=base64.b64encode(i["data"]).decode()) for i in INPUTS],
        expectedEntries=entries, expectedHead=entries[-1]["entryHash"], export=doc, scenarios=[])
    for s in scenarios():
        d = apply_ops(doc, s["ops"])
        blobs = dict(BLOBS)
        for k, val in s.get("blobOverride", {}).items():
            if val is None: blobs.pop(k, None)
            else: blobs[k] = base64.b64decode(val)
        use_blobs = "blobOverride" in s
        fails, _ = v.verify_export(d, blobs if use_blobs else None, s.get("requireBlobs", False))
        s["expect"] = sorted(f"{i}:{c}" for i, c in fails)
        out["scenarios"].append(s)
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "packages", "einvoice_vault", "test", "golden.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=2, sort_keys=True, ensure_ascii=True); f.write("\n")
    for s in out["scenarios"]: print(f"{s['name']:28s} -> {s['expect']}")

if __name__ == "__main__":
    main()
