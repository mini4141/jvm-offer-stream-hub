#!/usr/bin/env bash
# Load demo data: 2,000 offers (one update per offer id).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
bash "$ROOT/scripts/burst.sh" 2000 2000
