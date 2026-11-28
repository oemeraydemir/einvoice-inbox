#!/usr/bin/env python3
"""Reference implementation of the embedded-XML extraction algorithm used by
packages/einvoice_extract (Dart). Kept in Python so the algorithm can be checked against
real PDFs in an environment without a Dart SDK; the Dart code mirrors it step by step.

Algorithm (all on the raw bytes, decoded 1:1 as latin-1):
 1. Find every `stream` keyword followed by CRLF or LF.
 2. The dictionary is the text between the preceding `obj` and that `stream`.
 3. Keep streams whose dictionary mentions /EmbeddedFile.
 4. Data = from the end of the stream keyword to `endstream` (a direct /Length is not trusted).
 5. If /FlateDecode is in the dictionary, inflate (zlib); other filters are reported unsupported.
 6. A candidate is XML if, after an optional BOM and whitespace, it starts with `<`.
"""
import re, zlib, sys

STREAM_RE = re.compile(rb"stream(\r\n|\n)")

def extract_candidates(pdf: bytes):
    out, unsupported = [], []
    for m in STREAM_RE.finditer(pdf):
        # `endstream` also ends with "stream": skip those
        if m.start() >= 3 and pdf[m.start() - 3:m.start()] == b"end":
            continue
        obj_pos = pdf.rfind(b"obj", 0, m.start())
        if obj_pos < 0:
            continue
        d = pdf[obj_pos + 3:m.start()]
        if b"/EmbeddedFile" not in d:
            continue
        start = m.end()
        end = pdf.find(b"endstream", start)
        if end < 0:
            continue
        data = pdf[start:end]
        if data.endswith(b"\r\n"): data = data[:-2]
        elif data.endswith(b"\n") or data.endswith(b"\r"): data = data[:-1]
        if b"/FlateDecode" in d:
            try:
                data = zlib.decompress(data)
            except zlib.error:
                unsupported.append("inflate-failed"); continue
        elif b"/Filter" in d:
            unsupported.append("unsupported-filter"); continue
        out.append(data)
    return out, unsupported

def looks_like_xml(b: bytes) -> bool:
    t = b.lstrip(b"\xef\xbb\xbf \t\r\n")
    return t.startswith(b"<")

def root_name(xml: bytes):
    m = re.search(rb"<(?![?!])([A-Za-z_][\w.-]*:)?([A-Za-z_][\w.-]*)", xml)
    return m.group(2).decode() if m else None


import xml.etree.ElementTree as ET

NS_UBL_INVOICE = "urn:oasis:names:specification:ubl:schema:xsd:Invoice-2"
NS_UBL_CREDIT = "urn:oasis:names:specification:ubl:schema:xsd:CreditNote-2"
NS_CII = "urn:un:unece:uncefact:data:standard:CrossIndustryInvoice:100"

def local(tag):
    return tag.split("}", 1)[1] if tag.startswith("{") else tag

def ns_of(tag):
    return tag[1:].split("}", 1)[0] if tag.startswith("{") else None

def profile_for(spec):
    if spec is None: return None
    l = spec.lower()
    if "xeinkauf.de:kosit:xrechnung" in l: return "xrechnung"
    if "urn:factur-x.eu:1p0:extended" in l: return "extended"
    if "urn:factur-x.eu:1p0:basicwl" in l: return "basicwl"
    if "urn:factur-x.eu:1p0:basic" in l: return "basic"
    if "urn:factur-x.eu:1p0:minimum" in l: return "minimum"
    if "peppol.eu:2017:poacc:billing" in l: return "peppol"
    if l == "urn:cen.eu:en16931:2017": return "en16931"
    return "other"

def detect(xml_text):
    """Mirror of detectFormat() in packages/einvoice_extract. Returns (syntax, specId, profile)."""
    try:
        root = ET.fromstring(xml_text.encode("utf-8"))
    except ET.ParseError:
        return ("notXml", None, None)
    name, ns = local(root.tag), ns_of(root.tag)
    spec = None
    if name == "Invoice" and ns == NS_UBL_INVOICE: syntax = "ublInvoice"
    elif name == "CreditNote" and ns == NS_UBL_CREDIT: syntax = "ublCreditNote"
    elif name == "CrossIndustryInvoice" and ns == NS_CII: syntax = "cii"
    elif name == "CrossIndustryDocument": syntax = "zugferd1Legacy"
    elif name == "SCRDMCCBDACIOMessageStructure": syntax = "orderX"
    else: syntax = "unknownXml"
    if syntax in ("ublInvoice", "ublCreditNote"):
        for e in root.iter():
            if local(e.tag) == "CustomizationID" and (e.text or "").strip():
                spec = e.text.strip(); break
    elif syntax == "cii":
        for e in root.iter():
            if local(e.tag) == "GuidelineSpecifiedDocumentContextParameter":
                for c in e:
                    if local(c.tag) == "ID": spec = (c.text or "").strip() or None; break
                break
    return (syntax, spec, profile_for(spec) if spec else None)

def decode_xml(b):
    t = b.decode("utf-8", errors="replace")
    return t[1:] if t.startswith("\ufeff") else t

EN16931_SYNTAX = ("ublInvoice", "ublCreditNote", "cii")

def pick_invoice(cands):
    xmls = [decode_xml(c) for c in cands if looks_like_xml(c)]
    for x in xmls:
        if detect(x)[0] in EN16931_SYNTAX: return x
    for x in xmls:
        if detect(x)[0] == "zugferd1Legacy": return x
    return xmls[0] if xmls else None

def is_pdf(b):
    return b"%PDF-" in b[:1024]

if __name__ == "__main__":
    import glob, os, json, collections
    from pypdf import PdfReader
    expected, agree, diff = {}, 0, []
    for p in sorted(glob.glob(sys.argv[1] + "/**/*.pdf", recursive=True)):
        data = open(p, "rb").read()
        c, uns = extract_candidates(data)
        got = pick_invoice(c)
        syn, spec, prof = detect(got) if got else (None, None, None)
        expected[os.path.basename(p)] = dict(found=got is not None, syntax=syn, profile=prof)
        try:
            ref = any(k.lower().endswith(".xml") for k in PdfReader(p).attachments.keys())
        except Exception:
            ref = None
        if ref is None or ref == (got is not None): agree += 1
        else: diff.append(os.path.basename(p))
    n = len(expected)
    print(f"PDFs: {n}; agree with pypdf attachment listing: {agree}; differ: {diff}")
    print("found XML in", sum(v["found"] for v in expected.values()), "files")
    print("syntax:", dict(collections.Counter(v["syntax"] for v in expected.values() if v["found"])))
    print("profile:", dict(collections.Counter(v["profile"] for v in expected.values() if v["found"])))
    if len(sys.argv) > 2:
        json.dump(expected, open(sys.argv[2], "w", encoding="utf-8"), indent=1, sort_keys=True)
        print("wrote", sys.argv[2])
