#!/usr/bin/env python3
"""Reference proof-of-concept (Python, lxml): run the Tier-A subset (pure XPath 1.0) of the
official UBL Schematron asserts against official KoSIT sample invoices and compare the
valid/invalid outcome with the expected result in KoSIT's own assertions.xml.

Usage: python3 tool/run_poc.py <sources_dir>     (see tool/fetch_sources.sh)
This is a feasibility reference, NOT the product. The product is a Dart implementation.
"""
import sys, glob, os, re
from lxml import etree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from analyze_schematron import classify, SCH

A = "http://www.xoev.de/de/validator/framework/1/assertions"

def load_rules(path):
    root = etree.parse(path).getroot()
    ns = {n.get("prefix"): n.get("uri") for n in root.iter("{%s}ns" % SCH)}
    lets = {l.get("name"): l.get("value") or "" for l in root.iter("{%s}let" % SCH)}
    rules = []
    for rule in root.iter("{%s}rule" % SCH):
        ctx = rule.get("context")
        for a in rule.findall("{%s}assert" % SCH):
            test = " ".join((a.get("test") or "").split())
            tier, _ = classify(test + " " + ctx, lets)
            rules.append(dict(id=a.get("id"), ctx=ctx, test=test, tier=tier))
    return rules, ns

def run(rules, ns, inst):
    doc = etree.parse(inst)
    failed, executed, skipped = set(), 0, 0
    for r in rules:
        if r["tier"] != "A" or "$" in r["test"] + r["ctx"]:
            skipped += 1; continue
        try:
            for n in doc.xpath(r["ctx"], namespaces=ns):
                executed += 1
                if not n.xpath("boolean(%s)" % r["test"], namespaces=ns):
                    failed.add(r["id"])
        except etree.XPathError:
            skipped += 1
    return executed, skipped, sorted(failed)

def expected_valid(assertions_xml):
    exp = {}
    for a in etree.parse(assertions_xml).getroot().iter("{%s}assertion" % A):
        t = " ".join((a.get("test") or "").split())
        rd = a.get("report-doc")
        if t == "rep:report/@valid = 'true'": exp[rd] = True
        elif t == "not(rep:report/@valid = 'true')": exp[rd] = False
    return exp

if __name__ == "__main__":
    base = sys.argv[1].rstrip("/") + "/"
    kosit = base + "validator-configuration-xrechnung-master/"
    rules, ns = [], {}
    for p in [base + "CEN-EN16931-UBL.sch",
              base + "xrechnung-schematron-master/src/validation/schematron/ubl/XRechnung-UBL-validation.sch"]:
        r, n = load_rules(p); rules += r; ns.update(n)
    ns = {k: v for k, v in ns.items() if k}
    print(f"asserts loaded: {len(rules)}; Tier-A (pure XPath 1.0): {sum(r['tier']=='A' for r in rules)}")
    exp = expected_valid(kosit + "src/test/assertions.xml")
    ok = total = 0
    for inst in sorted(glob.glob(kosit + "src/test/instances/processing-valid/ubl*.xml")):
        name = os.path.basename(inst).replace(".xml", "-report.xml")
        ex, sk, failed = run(rules, ns, inst)
        got_valid = not failed
        if name in exp:
            total += 1; match = (got_valid == exp[name]); ok += match
            verdict = "MATCH" if match else "MISMATCH"
        else:
            verdict = "no ground truth"
        print(f"{os.path.basename(inst):42s} expected_valid={exp.get(name)!s:5s} got_valid={got_valid!s:5s} {verdict:16s} failed={failed}")
    print(f"\noutcome agreement with KoSIT ground truth: {ok}/{total}")
