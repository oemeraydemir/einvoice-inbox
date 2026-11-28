# Feasibility: official Schematron rules on-device
> **Update 2026-11-23 (Day 2):** see `RIVALS.md`. The approach studied here already exists in Rust (Promaris) and SaxonJS (e-invoice-checker). This study is context only and does not by itself justify a new engine.


Date: 2026-11-23. Sources: OpenPEPPOL `CEN-EN16931-UBL.sch` (Schematron 1.3.16, 2026-04-10),
KoSIT `xrechnung-schematron` (UBL, CII), KoSIT `validator-configuration-xrechnung` (test instances).

## Question
Can the official rules, written for XSLT 2 (`queryBinding="xslt2"`), run in a small
on-device engine, or does that need a full XPath 2.0 / XSLT 2.0 processor?

## Method 1: static classification of 1087 asserts
Every `assert` test expression was classified by regular-expression feature detection
(`tool/analyze_schematron.py`; heuristic, not a parser).
- Tier A: plain XPath 1.0 constructs.
- Tier B: XPath 1.0 plus a small function library (`matches`, `replace`, `exists`, `abs`, ...).
- Tier C: needs XPath 2.0 core (`xs:` casts, `for`, `some/every`, `if`, sequences, user functions).

| Rule set | Asserts | A | B | C |
|---|---|---|---|---|
| EN16931-UBL | 979 | 814 | 121 | 44 |
| XRechnung-UBL | 56 | 36 | 5 | 15 |
| XRechnung-CII | 52 | 37 | 5 | 10 |
| **Total** | **1087** | **887 (82%)** | **131 (12%)** | **69 (6%)** |

Tier-C drivers: xs-cast/constructor (48), sequence-literal (14), some/every (10), user-function (4), regex-in-sequence (2), value-compare (1), if-then-else (1).
Full per-rule table: `docs/rule_feasibility.csv`.

## Method 2: execution against official samples
`tool/run_poc.py` executes the Tier-A asserts (850 of 1,035 UBL asserts) with a plain XPath 1.0
engine against KoSIT's sample invoices and compares valid/invalid with KoSIT's own
`assertions.xml`. Result: **7 of 7 outcomes agree** (`docs/poc_result.txt`).

## What this shows, and what it does not
- Shows: roughly 82% of the rules need only XPath 1.0, and a plain evaluator reproduces the
  official valid/invalid verdict on the 7 sample invoices that have ground truth.
- Does NOT show: that a Dart engine works (none exists yet), rule-ID-level equality with
  the official validator, coverage of the Tier-C rules (~6%), or CII/ZUGFeRD end-to-end.
- Tier C is the real technical risk and the main work of the funded phase: a minimal
  XPath 2.0 subset (casts, `some/every`, `for`, `if`, the XRechnung IBAN function) in Dart.
- Not yet checked: existing Dart/Flutter XPath packages and their coverage, other rivals,
  and the EN 16931 CII rule file (only UBL was analysed).
