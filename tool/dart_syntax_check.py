#!/usr/bin/env python3
"""Syntax-only check of Dart files with tree-sitter (pip install tree-sitter-language-pack).
This finds parse errors. It is NOT a type check: `dart analyze` and `dart test` (CI) are the authority."""
import sys, pathlib
from tree_sitter_language_pack import get_parser

def errors(node, out):
    if node.type == "ERROR" or node.is_missing:
        out.append((node.start_point[0] + 1, node.start_point[1] + 1, node.type, node.text[:60] if node.text else b""))
    for c in node.children:
        errors(c, out)

def main(roots):
    parser = get_parser("dart")
    bad = total = 0
    for root in roots:
        for p in sorted(pathlib.Path(root).rglob("*.dart")):
            total += 1
            src = p.read_bytes()
            tree = parser.parse(src)
            errs = []
            errors(tree.root_node, errs)
            if errs:
                bad += 1
                print(f"{p}: {len(errs)} parse problem(s), first: line {errs[0][0]}:{errs[0][1]} {errs[0][2]} {errs[0][3]!r}")
    print(f"{total} Dart files checked, {bad} with parse problems")
    return 1 if bad else 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:] or ["."]))
