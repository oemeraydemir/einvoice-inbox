#!/usr/bin/env python3
"""Writes packages/einvoice_consistency/test/golden.json (cases + expected statuses from the Python reference)."""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ref_consistency as c

def cii(number="RE-2026-0042", vat="DE123456789", iban="DE02120300000000202051", gross="1234.56", due="1234.56"):
    parts = ['<?xml version="1.0" encoding="UTF-8"?>',
      '<rsm:CrossIndustryInvoice xmlns:rsm="urn:un:unece:uncefact:data:standard:CrossIndustryInvoice:100" xmlns:ram="urn:un:unece:uncefact:data:standard:ReusableAggregateBusinessInformationEntity:100">',
      f'<rsm:ExchangedDocument><ram:ID>{number}</ram:ID></rsm:ExchangedDocument>',
      '<rsm:SupplyChainTradeTransaction><ram:ApplicableHeaderTradeAgreement><ram:SellerTradeParty>']
    if vat: parts.append(f'<ram:SpecifiedTaxRegistration><ram:ID schemeID="VA">{vat}</ram:ID></ram:SpecifiedTaxRegistration>')
    parts.append('</ram:SellerTradeParty></ram:ApplicableHeaderTradeAgreement><ram:ApplicableHeaderTradeSettlement>')
    if iban: parts.append(f'<ram:SpecifiedTradeSettlementPaymentMeans><ram:PayeePartyCreditorFinancialAccount><ram:IBANID>{iban}</ram:IBANID></ram:PayeePartyCreditorFinancialAccount></ram:SpecifiedTradeSettlementPaymentMeans>')
    parts.append(f'<ram:SpecifiedTradeSettlementHeaderMonetarySummation><ram:GrandTotalAmount>{gross}</ram:GrandTotalAmount><ram:DuePayableAmount>{due}</ram:DuePayableAmount></ram:SpecifiedTradeSettlementHeaderMonetarySummation>')
    parts.append('</ram:ApplicableHeaderTradeSettlement></rsm:SupplyChainTradeTransaction></rsm:CrossIndustryInvoice>')
    return "".join(parts)

CASES = [
  ("consistent-german-format", cii(), "Rechnung Nr. RE-2026-0042\nUSt-IdNr. DE 123 456 789\nIBAN DE02 1203 0000 0000 2020 51\nGesamtbetrag 1.234,56 EUR\nZahlbetrag 1.234,56 EUR"),
  ("iban-swapped-in-xml", cii(iban="DE89370400440532013000"), "Rechnung RE-2026-0042 DE123456789 IBAN DE02 1203 0000 0000 2020 51 1.234,56 EUR"),
  ("amount-differs", cii(gross="1334.56", due="1334.56"), "RE-2026-0042 DE123456789 DE02120300000000202051 1.234,56 EUR"),
  ("us-number-format", cii(gross="1234.56", due="1234.56"), "RE-2026-0042 DE123456789 DE02120300000000202051 Total 1,234.56"),
  ("plain-decimal-comma", cii(gross="99.90", due="99.90"), "RE-2026-0042 DE123456789 DE02120300000000202051 99,90 EUR"),
  ("space-thousands", cii(gross="12345.00", due="12345.00"), "RE-2026-0042 DE123456789 DE02120300000000202051 12 345,00 EUR"),
  ("amount-embedded-in-longer-number", cii(gross="234.56", due="234.56"), "RE-2026-0042 DE123456789 DE02120300000000202051 1234,56 EUR"),
  ("iban-not-printed", cii(), "RE-2026-0042 DE123456789 1.234,56 EUR"),
  ("no-iban-in-xml", cii(iban=None), "RE-2026-0042 DE123456789 1.234,56 EUR"),
  ("no-vat-in-xml", cii(vat=None), "RE-2026-0042 DE02120300000000202051 1.234,56 EUR"),
  ("invoice-number-split-by-layout", cii(number="RE-2026-0042"), "RE- 2026-0042 DE123456789 DE02120300000000202051 1.234,56"),
  ("different-invoice-number", cii(number="RE-2026-0099"), "RE-2026-0042 DE123456789 DE02120300000000202051 1.234,56"),
  ("non-breaking-space-thousands", cii(gross="1234.56", due="1234.56"), "RE-2026-0042 DE123456789 DE02120300000000202051 1\u00a0234,56"),
  ("lowercase-iban-in-text", cii(), "RE-2026-0042 de123456789 de02120300000000202051 1.234,56"),
]
out = [dict(name=n, xml=x, text=t, expect=c.check(x, t)) for n, x, t in CASES]
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "packages", "einvoice_consistency", "test", "golden.json")
os.makedirs(os.path.dirname(path), exist_ok=True)
json.dump(out, open(path, "w", encoding="utf-8"), indent=1, sort_keys=True, ensure_ascii=True)
for o in out: print(f"{o['name']:36s} {o['expect']}")
