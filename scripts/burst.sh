#!/usr/bin/env bash
# Publish N offer updates through offer-service (works locally and in the cloud) and wait until the consumer lag is 0.
# Usage: burst.sh [N] [IDS]   env: OFFER_URL
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
N="${1:-5000}"; IDS="${2:-2000}"
curl -sf -X POST "$OFFER_URL/admin/burst?n=$N&ids=$IDS"; echo
start=$(date +%s)
while true; do
  out="$(curl -sf "$OFFER_URL/admin/lag" || true)"
  echo "$(date +%H:%M:%S) $out"
  if echo "$out" | grep -q '"lag":0'; then break; fi
  [ $(( $(date +%s) - start )) -lt 180 ] || { echo "lag did not reach 0" >&2; exit 1; }
  sleep 2
done
echo "burst of $N updates consumed in $(( $(date +%s) - start ))s (lag 0)"
