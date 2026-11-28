#!/usr/bin/env bash
# Downloads real ZUGFeRD / Factur-X sample PDFs (Mustang project, Apache-2.0) for verification.
# The files are NOT redistributed in this repository.
set -euo pipefail
D="${1:-corpus}"
git clone -q --depth 1 --filter=blob:none --no-checkout https://github.com/ZUGFeRD/mustangproject.git "$D/.mp"
cd "$D/.mp"
git sparse-checkout init --no-cone >/dev/null 2>&1
git sparse-checkout set --no-cone '/library/src/test/resources/*.pdf' '/library/src/test/resources/ZF252_Beispiele/**/*.pdf' '/Mustang-CLI/src/test/resources/*.pdf'
git checkout -q HEAD
cd ../..
find "$D/.mp" -name '*.pdf' -not -path '*/.git/*' -exec cp {} "$D/" \;
echo "PDFs: $(ls "$D"/*.pdf | wc -l)"
