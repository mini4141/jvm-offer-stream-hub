#!/usr/bin/env bash
# Capture proof for a phase. Usage: capture-proof.sh phase1 | phase2
# phase1 builds and starts the local stack, drives every feature, runs all tests and renders the screenshots, then tears everything down.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$ROOT"
phase="${1:?usage: capture-proof.sh phase1|phase2}"
shot() { node scripts/capture.mjs text "$1" "$2" "$3"; }

case "$phase" in
  phase1)
    P=proof/phase1-local; mkdir -p "$P"/{screenshots,logs,tests} .local
    bash scripts/dev-up.sh 2>&1 | grep -v '^{' | tee "$P/logs/dev-up.txt"
    bash scripts/seed.sh 2>&1 | tee "$P/logs/seed.txt"
    {
      echo "# burst of 5,000 offer updates, consumer lag until 0"
      bash scripts/burst.sh 5000 2000
    } 2>&1 | tee "$P/logs/burst-lag.txt"
    {
      echo "offers rows in PostgreSQL:   $(docker compose exec -T postgres psql -U offers -d offers -tAc 'select count(*) from offer')"
      echo "history docs in MongoDB:     $(docker compose exec -T mongo mongosh --quiet offers --eval 'db.offer_history.countDocuments()')"
    } | tee "$P/logs/ingest-counts.txt"
    docker compose exec -T mongo mongosh --quiet offers --eval 'db.offer_history.find({offerId:5},{_id:0}).sort({at:-1}).limit(3).toArray()' | tee "$P/logs/mongo-history.txt"
    {
      echo "# F2: read sources for offer 7 (X-Source header)"
      for i in 1 2; do echo "GET /offers/7 -> $(curl -si "$OFFER_URL/offers/7" | grep -i '^x-source' | tr -d '\r')"; done
      echo "POST /admin/evict/7 -> $(curl -s -X POST "$OFFER_URL/admin/evict/7")"
      echo "GET /offers/7 (after eviction) -> $(curl -si "$OFFER_URL/offers/7" | grep -i '^x-source' | tr -d '\r')"
      echo "GET /offers/7 -> $(curl -si "$OFFER_URL/offers/7" | grep -i '^x-source' | tr -d '\r')"
      echo; echo "# offer-service log lines"
      docker compose logs offer-service 2>/dev/null | grep -E 'actor-eviction|cache (hit|miss) offer=7' | sed -E 's/^[^{]*//' | sed -E 's/.*"message":"([^"]*)".*/\1/' | tail -8
    } 2>&1 | tee "$P/logs/actor-eviction.txt"
    {
      echo "# F3: order flow"
      echo "POST /orders -> $(curl -s -X POST "$ORDER_URL/orders" -H 'content-type: application/json' -d '{"offerId":7,"qty":2}')"
      echo "GET /orders/1 -> $(curl -s "$ORDER_URL/orders/1")"
      echo "orders.created on Kafka:"
      MSYS_NO_PATHCONV=1 docker compose exec -T kafka /opt/kafka/bin/kafka-console-consumer.sh --bootstrap-server localhost:9092 --topic orders.created --from-beginning --max-messages 1 --timeout-ms 15000 2>/dev/null
    } | tee "$P/logs/order-flow.txt"
    TEST_OUT="$P/tests" bash scripts/test-all.sh
    grep -E 'Tests run:|BUILD' "$P/tests/maven-verify.log" >"$P/logs/tests-java.txt"
    cp "$P/tests/helm-lint.txt" "$P/logs/helm-lint.txt"
    docker compose logs offer-service 2>/dev/null | grep -m3 '"logger_name":"hub' | cut -c1-400 >"$P/logs/structured-log-sample.txt" || true
    bash scripts/kind-demo.sh "$P/logs"
    shot "$P/logs/burst-lag.txt" "$P/screenshots/01-kafka-lag.png" "Kafka consumer lag during a 5,000-update burst"
    node scripts/capture.mjs url "file:///$(pwd -W 2>/dev/null || pwd)/$P/tests/gatling-report/index.html" "$P/screenshots/02-latency.png"
    node scripts/capture.mjs url "https://github.com/mini4141/jvm-offer-stream-hub/actions" "$P/screenshots/03-ci.png"
    shot "$P/logs/actor-eviction.txt" "$P/screenshots/04-read-path.png" "Read path: Redis, actor, PostgreSQL"
    shot "$P/logs/order-flow.txt" "$P/screenshots/05-order-flow.png" "Order created and event on Kafka"
    shot "$P/logs/kind-helm.txt" "$P/screenshots/06-kind-helm.png" "Helm chart on kind"
    bash scripts/dev-down.sh
    ;;
  phase2)
    P=proof/phase2-cloud; mkdir -p "$P"/{screenshots,logs,tests}
    source scripts/cloud-lib.sh; az_check
    redact() { sed -E "s/$SUB/<SUBSCRIPTION_ID>/g; s/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/<ID>/g; s/[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}/<IP>/g; s/(password|key|secret)[^ ,]*/\\1<REDACTED>/Ig"; }
    { az resource list -g "$RG" --subscription "$SUB" --query '[].{name:name,type:type,location:location,sku:sku.name}' -o table; echo; tf output; } 2>&1 | redact >"$P/resources.txt"
    { kubectl get nodes -o wide; echo; kubectl get pods,svc -o wide; echo; helm list; } 2>&1 | redact >"$P/logs/cloud-pods.txt"
    az aks show -g "$RG" --subscription "$SUB" -n "$(tf output -raw aks_name)" --query '{name:name,version:kubernetesVersion,vmSize:agentPoolProfiles[0].vmSize,nodes:agentPoolProfiles[0].count,state:powerState.code}' -o yaml 2>&1 | redact >"$P/logs/aks.txt"
    sed -E 's#http://[0-9.]+#http://<IP>#g' "$P/logs/cloud-burst.txt" >"$P/logs/cloud-burst.tmp" && mv "$P/logs/cloud-burst.tmp" "$P/logs/cloud-burst.txt"
    shot "$P/logs/cloud-burst.txt" "$P/screenshots/03-cloud-burst.png" "Cloud: burst through Event Hubs, read path and order on AKS"
    node scripts/capture.mjs url "file:///$(pwd -W 2>/dev/null || pwd)/$P/tests/gatling-report/index.html" "$P/screenshots/01-cloud-latency.png"
    shot "$P/logs/cloud-pods.txt" "$P/screenshots/02-cloud-pods.png" "Cloud: AKS node, pods and services"
    shot "$P/resources.txt" "$P/screenshots/04-cloud-resources.png" "Cloud: deployed resources (Terraform)"
    ;;
  *) echo "unknown phase" >&2; exit 1 ;;
esac
