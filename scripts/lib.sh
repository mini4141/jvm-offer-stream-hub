#!/usr/bin/env bash
# Shared helpers. Source from other scripts.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export ROOT
OFFER_URL="${OFFER_URL:-http://localhost:8080}"
ORDER_URL="${ORDER_URL:-http://localhost:8081}"
mvn_cmd() {
  if command -v mvn >/dev/null 2>&1; then mvn "$@"; return; fi
  local m; m="$(ls "$HOME"/.m2/wrapper/dists/apache-maven-*/*/bin/mvn 2>/dev/null | tail -1)"
  [ -n "$m" ] || { echo "Maven not found" >&2; return 1; }
  "$m" "$@"
}
wait_http() { # url, tries
  for _ in $(seq 1 "${2:-60}"); do curl -sf "$1" >/dev/null && return 0; sleep 2; done
  echo "timeout waiting for $1" >&2; return 1
}
