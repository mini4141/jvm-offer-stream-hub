#!/usr/bin/env bash
# Deploy to Azure from this PC: Terraform, image push to ACR, Helm install, schema job, burst and Gatling run.
# Writes the start time to .local/cloud-start.txt and the public URLs to .local/cloud-url.txt.
source "$(dirname "${BASH_SOURCE[0]}")/cloud-lib.sh"
cd "$ROOT"
az_check
date -u +%Y-%m-%dT%H:%M:%SZ >"$ROOT/.local/cloud-start.txt"

# 1. infrastructure
tf init -input=false
# Some subscriptions refuse the smallest PostgreSQL SKU in a region: try the next one (each retry only creates what is missing).
applied=""
for sku in ${PG_SKUS:-GP_Standard_D2ds_v4 GP_Standard_D2s_v3 B_Standard_B1ms B_Standard_B2s}; do
  echo "terraform apply with PostgreSQL SKU $sku"
  # a server whose creation was refused is dropped asynchronously; wait so the next try does not collide with it
  while az postgres flexible-server list -g "$RG" --subscription "$SUB" --query "[?state=='Dropping'].name" -o tsv 2>/dev/null | grep -q .; do sleep 10; done
  if tf apply -auto-approve -input=false -var "subscription_id=$SUB" -var "pg_sku_name=$sku"; then applied=1; break; fi
done
[ -n "$applied" ] || { echo "terraform apply failed for every PostgreSQL SKU" >&2; exit 1; }
out() { tf output -raw "$1"; }
ACR="$(out acr_name)"; LOGIN="$(out acr_login_server)"; KV="$(out key_vault)"; AKS="$(out aks_name)"

# 2. images to ACR
ACR_PW="$(out acr_admin_password)"
echo "$ACR_PW" | docker login "$LOGIN" -u "$(out acr_admin_username)" --password-stdin
mvn_cmd -q -B -DskipTests package
TAG="0.1.0-$(date -u +%H%M%S)"   # unique per deploy so nodes never reuse a cached image
for m in offer-service order-service; do
  docker build -q --build-arg MODULE=$m -t "$LOGIN/jvm-offer-stream-hub/$m:$TAG" .
  docker push -q "$LOGIN/jvm-offer-stream-hub/$m:$TAG"
done

# 3. cluster credentials and secrets (read back from Key Vault)
az aks get-credentials --subscription "$SUB" -g "$RG" -n "$AKS" --file "$KUBECONFIG" --overwrite-existing >/dev/null
kv() { az keyvault secret show --subscription "$SUB" --vault-name "$KV" --name "$1" --query value -o tsv; }
kubectl create secret generic hub-secrets --dry-run=client -o yaml \
  --from-literal=kafka-jaas="$(kv kafka-jaas)" --from-literal=postgres-url="$(kv postgres-url)" \
  --from-literal=postgres-user="$(kv postgres-user)" --from-literal=postgres-password="$(kv postgres-password)" \
  --from-literal=postgres-psql-url="$(kv postgres-psql-url)" --from-literal=mongo-uri="$(kv mongo-uri)" \
  --from-literal=redis-password="$(kv redis-password)" | kubectl apply -f - >/dev/null
kubectl create secret docker-registry acr-pull --dry-run=client -o yaml --docker-server="$LOGIN" \
  --docker-username="$(out acr_admin_username)" --docker-password="$ACR_PW" | kubectl apply -f - >/dev/null

# 4. Helm (the pre-install hook Job applies db/schema.sql)
cp db/schema.sql charts/offer-hub/schema.sql
helm upgrade --install hub charts/offer-hub --wait --timeout 12m \
  --set image.registry="$LOGIN" --set image.tag="$TAG" --set imagePullSecret=acr-pull \
  --set config.kafkaBootstrap="$(out kafka_bootstrap)" --set config.redisHost="$(out redis_host)"

# 5. public endpoints
ip() { for _ in $(seq 1 60); do v="$(kubectl get svc "$1" -o jsonpath='{.status.loadBalancer.ingress[0].ip}')"; [ -n "$v" ] && { echo "$v"; return; }; sleep 5; done; return 1; }
OFFER_IP="$(ip offer-service)"; ORDER_IP="$(ip order-service)"
printf 'OFFER_URL=http://%s\nORDER_URL=http://%s\n' "$OFFER_IP" "$ORDER_IP" >"$ROOT/.local/cloud-url.txt"
wait_http "http://$OFFER_IP/actuator/health" 90
wait_http "http://$ORDER_IP/actuator/health" 90
echo "deployed: offer-service http://$OFFER_IP  order-service http://$ORDER_IP"
