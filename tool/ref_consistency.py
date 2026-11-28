#!/usr/bin/env python3
"""Reference proof of concept: does the PDF text agree with the embedded XML?

Idea (membership instead of extraction): do not try to parse fields out of free-flowing PDF text
(error-prone: many layouts, number formats, sub-totals). Instead take the few
fraud-relevant values from the trusted XML and check whether each one is visible in the PDF text.
Values checked: invoice number, seller VAT id, IBAN, gross total, amount due.
A value that is not visible is a *warning* (it may simply not be printed); a PDF that shows a
DIFFERENT value cannot be detected by membership alone, see the simulation below.
Usage: ref_consistency.py <corpus_dir> [pypdf|pdfminer]
"""
import glob, io, os, re, sys, collections
from decimal import Decimal, InvalidOperation
import xml.etree.ElementTree as ET
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ref_extract as r

def local(t): return t.split("}", 1)[1] if t.startswith("}") is False and "}" in t else t

def find_text(root, path_names):
    """first element whose ancestor chain (local names) ends with path_names"""
    def walk(el, chain):
        chain = chain + [local(el.tag)]
        if chain[-len(path_names):] == path_names and (el.text or "").strip():
            return el.text.strip()
        for c in el:
            v = walk(c, chain)
            if v: return v
        return None
    return walk(root, [])

def xml_values(xml_text):
    root = ET.fromstring(xml_text.encode("utf-8"))
    v = {}
    v["invoice_number"] = find_text(root, ["ExchangedDocument", "ID"])
    v["iban"] = find_text(root, ["PayeePartyCreditorFinancialAccount", "IBANID"])
    v["gross"] = find_text(root, ["SpecifiedTradeSettlementHeaderMonetarySummation", "GrandTotalAmount"])
    v["due"] = find_text(root, ["SpecifiedTradeSettlementHeaderMonetarySummation", "DuePayableAmount"])
    # seller VAT id
    seller = None
    for el in root.iter():
        if local(el.tag) == "SellerTradeParty":
            for t in el.iter():
                if local(t.tag) == "SpecifiedTaxRegistration":
                    for i in t:
                        if local(i.tag) == "ID" and i.get("schemeID") == "VA" and (i.text or "").strip():
                            seller = i.text.strip()
            break
    v["vat_id"] = seller
    return v

def pdf_text(data, engine):
    if engine == "pdfminer":
        from pdfminer.high_level import extract_text
        return extract_text(io.BytesIO(data))
    from pypdf import PdfReader
    return "\n".join((p.extract_text() or "") for p in PdfReader(io.BytesIO(data)).pages)

def norm_text(t):
    return t.replace("\u00a0", " ").replace("\u202f", " ")

def amount_variants(s):
    """Plain, German, US and space-grouped spellings of a 2-decimal amount. Other shapes: no variants."""
    if not isinstance(s, str) or not re.fullmatch(r"-?\d+(\.\d{1,2})?", s.strip()): return []
    try: d = Decimal(s.strip())
    except InvalidOperation: return []
    a = f"{d:.2f}"
    us = f"{d:,.2f}"                       # 1,234.56
    de = us.replace(",", "X").replace(".", ",").replace("X", ".")  # 1.234,56
    sp = us.replace(",", " ").replace(".", ",")                    # 1 234,56
    return list({a, a.replace(".", ","), us, de, sp})

def visible(kind, value, text):
    if not value: return None
    t = norm_text(text)
    if kind == "iban" or kind == "vat_id":
        key = re.sub(r"\s+", "", value).upper()
        return key in re.sub(r"\s+", "", t).upper()
    if kind in ("gross", "due"):
        for var in amount_variants(value):
            if re.search(r"(?<![\d.,])" + re.escape(var) + r"(?!\d)", t): return True
        return False
    if kind == "invoice_number":
        return re.sub(r"\s+", "", value).lower() in re.sub(r"\s+", "", t).lower()

def tamper(kind, value):
    if kind in ("iban", "vat_id"):
        s = re.sub(r"\s+", "", value); i = len(s) - 3
        return s[:i] + str((int(s[i]) + 1) % 10 if s[i].isdigit() else 0) + s[i + 1:]
    if kind in ("gross", "due"):
        return str(Decimal(value) + Decimal("100.00"))
    return value + "9"

KINDS = ("invoice_number", "vat_id", "iban", "gross", "due")

def check(xml_text, text):
    """Status per field: visible | not-visible | not-in-xml. Mirror of checkConsistency() in Dart."""
    vals = xml_values(xml_text)
    out = {}
    for kind in KINDS:
        v = vals.get(kind)
        out[kind] = "not-in-xml" if not v else ("visible" if visible(kind, v, text) else "not-visible")
    return out

def main(corpus, engine):
    stats = collections.defaultdict(lambda: collections.Counter())
    n = 0
    for p in sorted(glob.glob(corpus + "/**/*.pdf", recursive=True)):
        data = open(p, "rb").read()
        got = r.pick_invoice(r.extract_candidates(data)[0])
        if got is None or r.detect(got)[0] != "cii": continue
        try:
            vals = xml_values(got); text = pdf_text(data, engine)
        except Exception:
            continue
        if len(re.sub(r"\s", "", text)) < 50:
            stats["_no_text_layer"]["files"] += 1; continue
        n += 1
        for kind in ("invoice_number", "vat_id", "iban", "gross", "due"):
            val = vals.get(kind)
            if not val: stats[kind]["not_in_xml"] += 1; continue
            stats[kind]["in_xml"] += 1
            if visible(kind, val, text):
                stats[kind]["visible"] += 1
                # simulation: attacker changes the XML value, PDF stays; membership must now fail
                if not visible(kind, tamper(kind, val), text): stats[kind]["tamper_detected"] += 1
                else: stats[kind]["tamper_missed"] += 1
    print(f"engine={engine}; CII invoices with a text layer: {n}; without text layer: {stats['_no_text_layer']['files']}")
    print(f"{'field':16s} {'in XML':>7s} {'visible in PDF':>15s} {'rate':>6s} {'tamper detected':>16s}")
    for kind in ("invoice_number", "vat_id", "iban", "gross", "due"):
        s = stats[kind]; ix = s["in_xml"]; vis = s["visible"]
        td = s["tamper_detected"]; tm = s["tamper_missed"]
        print(f"{kind:16s} {ix:7d} {vis:15d} {100*vis/max(ix,1):5.0f}% {td:8d}/{td+tm:<7d}")

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "pypdf")
