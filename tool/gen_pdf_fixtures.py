#!/usr/bin/env python3
"""Writes small synthetic fixtures for packages/einvoice_extract/test/fixtures (own work, Apache-2.0).
The PDFs are minimal hand-made files that contain `/EmbeddedFile` streams; they are not
valid PDF/A-3 and only exercise the stream scanner."""
import os, zlib, base64

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "packages", "einvoice_extract", "test", "fixtures")
os.makedirs(OUT, exist_ok=True)

UBL = """<?xml version="1.0" encoding="UTF-8"?>
<Invoice xmlns="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2" xmlns:cbc="urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2">
  <cbc:CustomizationID>urn:cen.eu:en16931:2017#compliant#urn:xeinkauf.de:kosit:xrechnung_3.0</cbc:CustomizationID>
  <cbc:ID>RE-2026-001</cbc:ID>
</Invoice>
"""
CII = """<?xml version="1.0" encoding="UTF-8"?>
<rsm:CrossIndustryInvoice xmlns:rsm="urn:un:unece:uncefact:data:standard:CrossIndustryInvoice:100" xmlns:ram="urn:un:unece:uncefact:data:standard:ReusableAggregateBusinessInformationEntity:100">
  <rsm:ExchangedDocumentContext>
    <ram:GuidelineSpecifiedDocumentContextParameter>
      <ram:ID>urn:cen.eu:en16931:2017</ram:ID>
    </ram:GuidelineSpecifiedDocumentContextParameter>
  </rsm:ExchangedDocumentContext>
</rsm:CrossIndustryInvoice>
"""
NOTE = '<?xml version="1.0"?><note>not an invoice</note>'

def pdf(objects):
    """objects: list of (dict_text, stream_bytes_or_None). Returns PDF bytes."""
    out = bytearray(b"%PDF-1.7\n%\xe2\xe3\xcf\xd3\n")
    for i, (d, s) in enumerate(objects, start=1):
        out += f"{i} 0 obj\n".encode()
        if s is None:
            out += d.encode() + b"\nendobj\n"
        else:
            out += d.replace("@LEN@", str(len(s))).encode() + b"\nstream\n" + s + b"\nendstream\nendobj\n"
    out += b"trailer\n<< /Root 1 0 R >>\n%%EOF\n"
    return bytes(out)

CATALOG = ("<< /Type /Catalog >>", None)

def emb(filter_name, data):
    flt = f" /Filter /{filter_name}" if filter_name else ""
    return (f"<< /Type /EmbeddedFile /Subtype /text#2Fxml{flt} /Length @LEN@ >>", data)

files = {
    "ubl_xrechnung.xml": UBL.encode(),
    "cii_en16931.xml": CII.encode(),
    "plain.pdf": pdf([CATALOG, emb(None, UBL.encode())]),
    "flate.pdf": pdf([CATALOG, emb("FlateDecode", zlib.compress(CII.encode()))]),
    "two_attachments.pdf": pdf([CATALOG, emb("FlateDecode", zlib.compress(NOTE.encode())), emb("FlateDecode", zlib.compress(UBL.encode()))]),
    "no_attachment.pdf": pdf([CATALOG, ("<< /Type /Page >>", None)]),
    "ascii85.pdf": pdf([CATALOG, emb("ASCII85Decode", base64.a85encode(UBL.encode(), adobe=True))]),
}
for name, data in files.items():
    open(os.path.join(OUT, name), "wb").write(data)
print("wrote", ", ".join(files))
