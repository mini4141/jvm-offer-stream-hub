#!/usr/bin/env bash
# Runs the Helm chart once on a throwaway kind cluster (local stand-ins for the cloud services), proves it serves, then deletes the cluster.
# Needs the images from dev-up.sh. Usage: kind-demo.sh [log-dir]
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$ROOT"
LOG="${1:-proof/phase1-local/logs}"; mkdir -p "$LOG"
CLUSTER=jvm-offer-stream-hub
cleanup() { if [ -n "${PF:-}" ]; then kill "$PF" 2>/dev/null || true; fi; kind delete cluster --name "$CLUSTER" >/dev/null 2>&1 || true; }
trap cleanup EXIT
{
  kind create cluster --name "$CLUSTER" --wait 120s
  kind load docker-image --name "$CLUSTER" jvm-offer-stream-hub/offer-service:0.1.0 jvm-offer-stream-hub/order-service:0.1.0
  cp db/schema.sql charts/offer-hub/schema.sql
  helm upgrade --install hub charts/offer-hub --set localDeps.enabled=true --set serviceType=ClusterIP --set image.pullPolicy=Never
  kubectl rollout status deploy --timeout=240s
  kubectl get pods -o wide
  kubectl port-forward svc/offer-service 18080:80 >/dev/null 2>&1 & PF=$!
  wait_http http://localhost:18080/actuator/health 60
  OFFER_URL=http://localhost:18080 bash scripts/burst.sh 1000 500
  echo "--- GET /offers/7"; curl -si http://localhost:18080/offers/7 | grep -E "^HTTP|X-Source|price"
  kubectl port-forward svc/order-service 18081:80 >/dev/null 2>&1 & PF2=$!
  wait_http http://localhost:18081/actuator/health 60
  echo "--- POST /orders (order-service calls offer-service by its Service name)"
  curl -sS -w '\nHTTP %{http_code}\n' -X POST http://localhost:18081/orders -H 'content-type: application/json' -d '{"offerId":7,"qty":2}' || true
  kubectl logs deploy/order-service --tail=5 | cut -c1-300
  kill "$PF2" 2>/dev/null || true
} 2>&1 | grep -v '^{' | tee "$LOG/kind-helm.txt"
test "${PIPESTATUS[0]}" -eq 0
