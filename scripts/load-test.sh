#!/usr/bin/env bash
# Gatling read-latency run (50 reads/s for 60 s). Needs the stack up and seeded. Usage: load-test.sh [out-dir]
# env: OFFER_URL, P95_MS (threshold, default 100)
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
OUT="${1:-proof/phase1-local/tests}"
cd "$ROOT/tests/gatling"
mkdir -p "$ROOT/$OUT"
mvn_cmd -B gatling:test -DbaseUrl="$OFFER_URL" -Dp95Ms="${P95_MS:-100}" 2>&1 | grep -v '^{' | tee "$ROOT/$OUT/gatling.log"
test "${PIPESTATUS[0]}" -eq 0
rm -rf "$ROOT/$OUT/gatling-report"; mkdir -p "$ROOT/$OUT/gatling-report"
cp -r target/gatling/*/. "$ROOT/$OUT/gatling-report/"
