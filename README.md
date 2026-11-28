# einvoice-inbox

[![ci](https://github.com/oemeraydemir/einvoice-inbox/actions/workflows/ci.yml/badge.svg)](https://github.com/oemeraydemir/einvoice-inbox/actions/workflows/ci.yml)

A privacy-first, local-first open-source toolkit for receiving, checking, reconciling and archiving electronic invoices (XRechnung, ZUGFeRD / Factur-X) with Dart and Flutter. Processing happens on the device: no cloud, no account.

**Deutsch (Kurzfassung):** Freie Dart-Bausteine für den lokalen Empfang von E-Rechnungen:
Format erkennen und XML aus ZUGFeRD-PDFs lesen (`einvoice_extract`), Originale unverändert und
manipulationssicher nachvollziehbar ablegen (`einvoice_vault`), prüfen, ob IBAN, Beträge und
Rechnungsnummer aus dem XML auch im PDF sichtbar sind (`einvoice_consistency`), und Prüfergebnisse
offizieller Engines einheitlich speichern (`einvoice_validate`). Alles läuft auf dem Gerät, ohne Cloud und Konto.
Status: früher Prototyp, siehe `docs/VERIFICATION_STATUS.md` (was geprüft ist und wie).

## What this is
Since 1 January 2025 every German business must be able to receive e-invoices (XRechnung, ZUGFeRD) and
keep them unchanged. This repository builds the open, on-device parts for that:

| Package | Purpose | Status |
|---|---|---|
| `einvoice_extract` | Detect UBL / CII / ZUGFeRD, read the XML embedded in a PDF, keep original bytes | code + tests, passing in CI |
| `einvoice_vault` | SHA-256 hash chain, audit export, verifier CLI, storage interface | code + tests, passing in CI |
| `einvoice_validate` | Engine-neutral findings model, SVRL reader | code + tests, passing in CI |
| `einvoice_consistency` | "PDF = XML?" check: are the XML's IBAN, totals, invoice number, VAT id visible in the PDF text | code + tests, passing in CI |
| encrypted storage, intake UI, engine adapter | see `docs/ROADMAP.md` | planned |

Validation rules are **not** re-implemented. The plan is to run the official artefacts through an existing
engine; the choice (Rust/WASI build vs. alternatives) is decided by measurement in milestone 1.

## What this is not
Not the official KoSIT validator, no certification, no legal or tax advice (`docs/GOBD_NOTES.md`).
The hash chain is tamper-*evident*, not tamper-proof (`docs/THREAT_MODEL.md`).

## Verification status
The four packages pass `dart analyze` and 64 Dart tests (vault 26, consistency 19, validate 5, extract 14, plus one optional
corpus test that is skipped by default), locally and in GitHub Actions (see the badge above). The tests compare the Dart code with golden
values produced by independent Python reference implementations in `tool/`.

What is **not** done yet: the PDF text adapter (the consistency check expects text from a PDF text extractor), encrypted storage,
the engine adapter for official validation rules, the intake UI and the Flutter reference app. The consistency check can be fooled by hidden
PDF text and does not read scans. The sample invoices are public test files, not real mail attachments.
Details: `docs/VERIFICATION_STATUS.md` and `docs/THREAT_MODEL.md`.

## Repository history
This repository was created on 2026-11-28 from an earlier working copy; its history therefore starts with one import commit.

## AI assistance
Parts of the code and documentation were drafted with AI assistance. The author reads, tests and maintains everything in this
repository; every claim about verification in `docs/VERIFICATION_STATUS.md` is backed by a test or a script you can run.

## About the early study files
`docs/FEASIBILITY.md`, `docs/rule_feasibility.csv`, `docs/poc_result.txt` and `tool/analyze_schematron.py` / `tool/run_poc.py` belong to an early study
of running the official Schematron rules on the device. That approach already exists elsewhere (see `docs/RIVALS.md`); the study is kept as context and is not the goal of this project.

## Dart quick start
```bash
cd packages/einvoice_vault   # or einvoice_extract, einvoice_consistency, einvoice_validate
dart pub get
dart analyze
dart test
```

## Try the reference tools
```bash
pip install pypdf lxml
tool/fetch_corpus.sh corpus             # public sample PDFs (not redistributed)
python tool/ref_extract.py corpus       # extraction check vs pypdf
python tool/e2e_demo.py corpus          # intake, audit export, verification, tamper detection
python tool/gen_golden.py               # regenerate vault golden vectors
```

## Licence
Apache-2.0 (`LICENSE`). Third-party rule sets keep their own licences (`NOTICE`).
