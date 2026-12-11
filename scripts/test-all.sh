#!/usr/bin/env bash
# Runs every local test layer: unit + Testcontainers integration (Maven), helm lint, then the Gatling latency run against the compose stack.
# Env: TEST_OUT (dir for reports, default proof/phase1-local/tests), SKIP_LOAD=1 to skip the Gatling run.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$ROOT"
OUT="${TEST_OUT:-proof/phase1-local/tests}"
mkdir -p "$OUT"
mvn_cmd -B verify 2>&1 | grep -v '^{' | tee "$OUT/maven-verify.log"
test "${PIPESTATUS[0]}" -eq 0
mkdir -p "$OUT/junit"; cp offer-service/target/surefire-reports/TEST-*.xml order-service/target/surefire-reports/TEST-*.xml "$OUT/junit/"
bash scripts/helm-lint.sh 2>&1 | tee "$OUT/helm-lint.txt"
if [ -z "${SKIP_LOAD:-}" ]; then bash scripts/load-test.sh "$OUT"; fi
echo "test-all: OK"
