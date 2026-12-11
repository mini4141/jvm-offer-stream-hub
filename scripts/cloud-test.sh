#!/usr/bin/env bash
# Smoke and load run against the deployed endpoints. Usage: cloud-test.sh <out-dir>   (default proof/phase2-cloud)
source "$(dirname "${BASH_SOURCE[0]}")/cloud-lib.sh"
cd "$ROOT"
OUT="${1:-proof/phase2-cloud}"; mkdir -p "$OUT"/{logs,tests,screenshots}
source "$ROOT/.local/cloud-url.txt"; export OFFER_URL ORDER_URL
{
  echo "# seed 2,000 offers, then a burst of 5,000 updates through Event Hubs"
  bash scripts/burst.sh 2000 2000
  bash scripts/burst.sh 5000 2000
  echo "# read path"
  for i in 1 2; do echo "GET /offers/7 -> $(curl -si "$OFFER_URL/offers/7" | grep -i '^x-source' | tr -d '\r')"; done
  echo "# order"
  echo "POST /orders -> $(curl -s -X POST "$ORDER_URL/orders" -H 'content-type: application/json' -d '{"offerId":7,"qty":2}')"
} 2>&1 | tee "$OUT/logs/cloud-burst.txt"
P95_MS="${P95_MS:-500}" bash scripts/load-test.sh "$OUT/tests"
