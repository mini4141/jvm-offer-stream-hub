# JVM Offer Stream Hub

A Java event-streaming backend for product offers and orders. Offer updates arrive on Kafka; a Spring Boot consumer writes PostgreSQL and a MongoDB history document; an Akka actor per hot offer feeds a Redis cache; an order service creates orders from the current offer price and publishes order events. Runs locally on Docker and kind, and on Azure (AKS, Event Hubs, PostgreSQL Flexible Server, Cosmos DB for MongoDB, Azure Cache for Redis) from Terraform.

[![ci](https://github.com/mini4141/jvm-offer-stream-hub/actions/workflows/ci.yml/badge.svg)](https://github.com/mini4141/jvm-offer-stream-hub/actions/workflows/ci.yml)

```mermaid
flowchart LR
  P[POST /admin/burst] --> K[Kafka or Event Hubs]
  K --> OS[offer-service Spring Boot]
  OS --> AK[Akka offer actors]
  AK --> RD[(Redis)]
  OS --> PG[(PostgreSQL)]
  OS --> MG[(MongoDB)]
  OR[order-service] -->|REST price lookup| OS
  OR --> PG
  OR --> K
  U[Client] --> OS
  U --> OR
```

## Quickstart (needs JDK 21, Docker Desktop, bash)

```bash
bash scripts/dev-up.sh        # build, start Kafka, Postgres, MongoDB, Redis and both services
bash scripts/seed.sh          # 2,000 offers
bash scripts/burst.sh 5000    # 5,000 updates, waits until consumer lag is 0
curl -si localhost:8080/offers/7        # X-Source: redis | actor | postgres
curl -X POST localhost:8081/orders -H 'content-type: application/json' -d '{"offerId":7,"qty":2}'
bash scripts/test-all.sh      # unit, Testcontainers, helm lint, Gatling read test
bash scripts/dev-down.sh
```

## Cloud (Azure)

`bash scripts/deploy.sh` creates everything from `infra/` (Terraform), pushes images, installs the Helm chart and runs the burst and Gatling test against the public endpoint. `bash scripts/destroy.sh` followed by `bash scripts/verify-destroyed.sh` removes it and checks that nothing billable is left. Needs `az login` and an Azure subscription.

## More

- Proof of every claim: [proof/README.md](proof/README.md)
- Write-up: [docs/PORTFOLIO.md](docs/PORTFOLIO.md)
- Decisions: [docs/DECISIONS.md](docs/DECISIONS.md), AI usage: [docs/AI_USAGE.md](docs/AI_USAGE.md)
