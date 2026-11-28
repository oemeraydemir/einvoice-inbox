#!/usr/bin/env bash
# Second public corpus (ZUGFeRD/corpus, Apache-2.0): ~150 PDFs from several producers incl. "fail" examples.
# Not redistributed here. Usage: tool/fetch_corpus_zugferd.sh corpus2
set -euo pipefail
D="${1:-corpus2}"
git clone -q --depth 1 --filter=blob:none --no-checkout https://github.com/ZUGFeRD/corpus.git "$D"
cd "$D" && git checkout -q HEAD && echo "PDFs: $(find . -name '*.pdf' -not -path './.git/*' | wc -l)"
