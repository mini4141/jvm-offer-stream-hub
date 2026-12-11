# SPECS.md: JVM Offer Stream Hub

## 1. Summary

A catalogue team pushes offer updates (price, stock) and customers read them with very low latency. Updates arrive on Kafka, a Spring Boot consumer writes PostgreSQL and a history document in MongoDB, and an Akka actor per hot offer feeds a Redis cache. A Java order service creates orders using the current offer price and publishes order events.

**Demo story:**
1. Start the stack and seed 2,000 offers.
2. Publish a burst of 5,000 updates to Kafka and watch the consumer lag drop to zero.
3. Query an offer over REST and show it served from Redis, then after an actor eviction from Postgres.
4. Place an order over REST and show the order event on Kafka.
5. Run the Gatling read test and show p95 latency; repeat on AKS.

## 2. Requirement coverage matrix

Each row is a requirement found in the mapped jobs, in generic words (no company names). `Covered by` points to code or config. `Proof` points to a file in `proof/`.

| Requirement | Covered by | Proof |
|---|---|---|
| Java services with Spring Boot and microservices | `offer-service`, `order-service` | `logs/tests-java.txt` |
| Apache Kafka producers and consumers | `offer-ingest` consumer, `orders.created` topic | `screenshots/01-kafka-lag.png` |
| Akka actors for low-latency state | `offer-service/actors` | `logs/actor-eviction.txt` |
| SQL with Hibernate / JPA, PostgreSQL | `offer-service/repo` | `logs/tests-java.txt` |
| NoSQL (MongoDB) | offer history writer | `logs/mongo-history.txt` |
| Redis caching | read-through cache | `screenshots/02-latency.png` |
| Maven builds, CI/CD | `pom.xml`, `.github/workflows` | `screenshots/03-ci.png` |
| Docker, Kubernetes, Helm | `charts/` | `logs/helm-lint.txt` |
| Terraform on cloud, Event Hubs as Kafka | `infra/` | `phase2-cloud/resources.txt` |
| Load and latency measurement | `tests/gatling` | `screenshots/02-latency.png` |

Mapped jobs (internal, kept out of the repo): 2, 5. Headline items: Java + Spring Boot + Kafka, Akka, SQL and NoSQL, Kubernetes.

## 3. Architecture

```mermaid
flowchart LR
  P[Producer script] --> K[Kafka or Event Hubs]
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

## 4. Repository layout

```
offer-service/    Java, Spring Boot, Akka, JPA
order-service/    Java, Spring Boot
tests/gatling/    load test
charts/           Helm chart
infra/            Terraform (azurerm)
scripts/  docs/  proof/
```

## 5. Features (end-to-end)

### F1: Offer ingest
- `offer-ingest` consumes `offers.updated`, writes PostgreSQL via Hibernate and a history document to MongoDB.
- A producer script `scripts/burst.sh N` publishes N updates.
- **Accept:** after a burst of 5,000 updates the consumer lag is 0 and the row count matches.

### F2: Hot offer cache
- One Akka typed actor per hot offer holds state and refreshes Redis.
- `GET /offers/{id}` reads Redis first, then the actor, then Postgres.
- **Accept:** the second read of an offer is served from Redis and logged as a cache hit.

### F3: Orders
- `order-service` creates an order by calling `offer-service` over REST for the price and publishes `orders.created`.
- REST `POST /orders` and `GET /orders/{id}`.
- **Accept:** an order is created, stored and its event appears on Kafka.

### F4: Latency run
- Gatling scenario reads 50 offers per second for 60 seconds; the report is saved.
- **Accept:** the report shows p95 below a documented threshold on the local stack.

## 6. Data model

- `offer(id, sku, price, stock, updated_at)` in PostgreSQL
- `order(id, offer_id, qty, price, status, created_at)` in PostgreSQL
- `offer_history` documents in MongoDB: `{offerId, price, stock, at}`

## 7. Interfaces

- **REST:** `GET /offers/{id}`, `POST /orders`, `GET /orders/{id}`, `/actuator/health`
- **Kafka topics:** `offers.updated`, `orders.created`

## 8. Test plan

| Layer | Test |
|---|---|
| Unit | JUnit 5 for price update and cache logic |
| Integration | Testcontainers run Kafka, Postgres, Mongo and Redis; one test per feature F1 to F3 |
| Load | Gatling read scenario, p95 saved |
| Chart | `helm lint` and `helm template` |

## 9. Phase 1: Local

Docker Compose runs Kafka (KRaft), PostgreSQL, MongoDB and Redis. Services run as containers; a kind cluster runs the Helm chart once. Local stand-ins: Kafka for Event Hubs, MongoDB for Cosmos DB, Postgres and Redis containers.

- [ ] `tests/`: JUnit XML, Gatling report
- [ ] `logs/`: consumer lag, actor eviction, helm lint
- [ ] `screenshots/01-kafka-lag.png`, `02-latency.png`, `03-ci.png`

## 10. Phase 2: Cloud (Azure)

| Local | Azure |
|---|---|
| Kafka | Event Hubs (Kafka endpoint) |
| PostgreSQL | Azure Database for PostgreSQL Flexible Server |
| MongoDB | Cosmos DB (MongoDB API, serverless) |
| Redis | Azure Cache for Redis Basic |
| kind | AKS |
| local registry | Azure Container Registry |

`scripts/deploy.sh`:
1. `terraform apply` creates the resource group, AKS, ACR, Event Hubs, Postgres, Cosmos DB, Redis and Key Vault.
2. Build and push images to ACR; `helm upgrade --install`.
3. Run the schema migration job and seed.
4. Run `burst.sh` and the Gatling read test against the public endpoint.

- [ ] `screenshots/01-cloud-latency.png`, `02-cloud-pods.png`
- [ ] `logs/cloud-burst.txt`, `resources.txt`

## 11. Phase 3: Destroy

`destroy.sh` scales workloads to 0, deletes LoadBalancer services and empties ACR, then deletes the resource group. `verify-destroyed.sh` checks for no AKS, Event Hubs, Postgres, Cosmos DB, Redis or registry.

## 12. Out of scope

No Cassandra, no schema registry, no auth, no multi-region.
