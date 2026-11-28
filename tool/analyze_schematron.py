#!/usr/bin/env python3
"""Static feasibility analysis of official Schematron rule sets.

Classifies every <assert>/<report> test expression by the XPath features it needs,
to estimate how much of the official rule set an on-device Dart evaluator must cover.
Tier A: plain XPath 1.0 (+ trivial functions)       -> trivial to evaluate
Tier B: XPath 1.0 + small XPath 2.0 function library -> needs a function library only
Tier C: needs XPath 2.0 language core                -> for/some/every/if/casts/sequences/user functions
"""
import re, sys, csv, json, collections
from lxml import etree

SCH = "http://purl.oclc.org/dsdl/schematron"
XSL = "http://www.w3.org/1999/XSL/Transform"

TIER_C = [
    ("for-expr", r"\bfor\s+\$"),
    ("some/every", r"\b(some|every)\s+\$"),
    ("if-then-else", r"\bif\s*\("),
    ("xs-cast/constructor", r"\bxs:[a-zA-Z]+\s*\("),
    ("cast/instance-of", r"\b(cast|castable|instance)\s+(as|of)\b"),
    ("user-function", r"\b(xr|u|cen|en|ext):[a-zA-Z0-9_-]+\s*\("),
    ("value-compare", r"\s(eq|ne|lt|le|gt|ge)\s"),
    ("idiv/range", r"\b(idiv|to)\b\s*\d|\bidiv\b"),
    ("set-ops", r"\b(intersect|except)\b"),
    ("sequence-literal", r"\(\s*'[^']*'\s*(,\s*'[^']*'\s*)+\)"),
    ("regex-in-sequence", r"\bindex-of\b|\bdistinct-values\b|\btokenize\b|\bstring-to-codepoints\b|\bcodepoints-to-string\b"),
]
TIER_B = [
    ("matches/replace", r"\b(matches|replace)\s*\("),
    ("exists/empty", r"\b(exists|empty)\s*\("),
    ("ends-with/case", r"\b(ends-with|upper-case|lower-case|compare)\s*\("),
    ("math", r"\b(abs|round-half-to-even|min|max|avg|floor|ceiling|round)\s*\("),
    ("string-join/format", r"\b(string-join|format-number|format-date)\s*\("),
    ("date/time", r"\b(current-date|current-dateTime|year-from-date|days-from-duration)\s*\("),
    ("doc/key", r"\b(doc|document|key|id)\s*\("),
]

def classify(expr, lets):
    full = expr
    c_hits = [n for n, rx in TIER_C if re.search(rx, full)]
    # one level of let-variable inlining so a rule using $var inherits the variable's needs
    for v in re.findall(r"\$([A-Za-z_][\w.-]*)", full):
        if v in lets:
            c_hits += [n for n, rx in TIER_C if re.search(rx, lets[v])]
    b_hits = [n for n, rx in TIER_B if re.search(rx, full)]
    if c_hits: return "C", sorted(set(c_hits))
    if b_hits: return "B", sorted(set(b_hits))
    return "A", []

def analyze(path, label):
    tree = etree.parse(path)
    root = tree.getroot()
    lets = {}
    for l in root.iter("{%s}let" % SCH):
        lets[l.get("name")] = l.get("value") or ""
    for v in root.iter("{%s}variable" % XSL):
        lets[v.get("name")] = v.get("select") or ""
    rows = []
    for el in root.iter("{%s}assert" % SCH, "{%s}report" % SCH):
        test = " ".join((el.get("test") or "").split())
        rule = el.getparent()
        ctx = rule.get("context") if rule is not None else ""
        tier, hits = classify(test + " " + (ctx or ""), lets)
        rows.append(dict(file=label, id=el.get("id"), flag=el.get("flag"), tier=tier,
                         features=";".join(hits), context=ctx, test=test[:400]))
    return rows, len(lets)

if __name__ == "__main__":
    out = []
    for label, p in [a.split("=", 1) for a in sys.argv[1:]]:
        rows, nlets = analyze(p, label)
        out += rows
        cnt = collections.Counter(r["tier"] for r in rows)
        print(f"{label}: {len(rows)} rules, {nlets} let/variables -> A={cnt['A']} B={cnt['B']} C={cnt['C']}")
    with open("rule_feasibility.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(out[0].keys())); w.writeheader(); w.writerows(out)
    tot = collections.Counter(r["tier"] for r in out)
    n = len(out)
    print(f"TOTAL {n}: A={tot['A']} ({100*tot['A']/n:.0f}%) B={tot['B']} ({100*tot['B']/n:.0f}%) C={tot['C']} ({100*tot['C']/n:.0f}%)")
    feat = collections.Counter(h for r in out if r["tier"] == "C" for h in r["features"].split(";") if h)
    print("Tier-C drivers:", feat.most_common())
