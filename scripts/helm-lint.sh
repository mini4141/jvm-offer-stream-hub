#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$ROOT"
cp db/schema.sql charts/offer-hub/schema.sql  # helm cannot read outside the chart
helm lint charts/offer-hub
helm template hub charts/offer-hub --set localDeps.enabled=true >/dev/null && echo "helm template (local deps) ok"
helm template hub charts/offer-hub >/dev/null && echo "helm template (cloud values) ok"
