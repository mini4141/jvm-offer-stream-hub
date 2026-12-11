#!/usr/bin/env bash
# Build both services and start the full local stack with Docker Compose.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$ROOT"
mvn_cmd -q -B -DskipTests package
docker compose up -d --build
wait_http "$OFFER_URL/actuator/health" 60
wait_http "$ORDER_URL/actuator/health" 60
echo "stack is up: offer-service $OFFER_URL, order-service $ORDER_URL"
