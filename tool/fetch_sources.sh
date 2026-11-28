#!/usr/bin/env bash
# Downloads the official rule sets and KoSIT test instances used by the feasibility tools.
set -euo pipefail
D="${1:-sources}"; mkdir -p "$D"; cd "$D"
curl -sSLO https://raw.githubusercontent.com/OpenPEPPOL/peppol-bis-invoice-3/master/rules/sch/CEN-EN16931-UBL.sch
curl -sSL -o xrechnung-schematron.zip https://codeload.github.com/itplr-kosit/xrechnung-schematron/zip/refs/heads/master
curl -sSL -o validator-configuration-xrechnung.zip https://codeload.github.com/itplr-kosit/validator-configuration-xrechnung/zip/refs/heads/master
unzip -q -o xrechnung-schematron.zip; unzip -q -o validator-configuration-xrechnung.zip
echo "done: $(pwd)"
