# JVM Offer Stream Hub: Kafka, Akka and Spring Boot offer pipeline on AKS

## The problem

Retail platforms must serve price and stock offers in milliseconds while orders flow through several services. Offer updates arrive in bursts. The read path has to stay fast during a burst, and every update has to end up in the system of record and in a history store.

## What I built

Offer updates arrive on Kafka. A Spring Boot consumer writes PostgreSQL through JPA and a history document to MongoDB, then hands the offer to an Akka typed actor (one actor per hot offer). The actor owns the hot state and refreshes Redis. `GET /offers/{id}` reads Redis first, then the actor, then PostgreSQL, and reports which one answered in an `X-Source` header. A second Spring Boot service creates orders: it looks up the price over REST, stores the order and publishes `orders.created`. The same code runs on Docker Compose, on kind with a Helm chart, and on Azure (Event Hubs through its Kafka endpoint, PostgreSQL Flexible Server, Cosmos DB with the MongoDB API, Azure Cache for Redis, AKS), all created from Terraform and removed again by a destroy script that is checked.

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

## Stack and where each item is used

| Requirement | Where | Proof |
|---|---|---|
| Java 21, Spring Boot 3 microservices | `offer-service`, `order-service` | [tests](../proof/phase1-local/logs/tests-java.txt) |
| Apache Kafka producers and consumers | burst producer, `offer-ingest` consumer group, `orders.created` | [lag screenshot](../proof/phase1-local/screenshots/01-kafka-lag.png) |
| Akka typed actors for low-latency state | `offer-service/actors` | [read path](../proof/phase1-local/screenshots/04-read-path.png) |
| SQL with JPA/Hibernate, PostgreSQL | `Offer`, `Order` entities, `db/schema.sql` | [counts](../proof/phase1-local/logs/ingest-counts.txt) |
| NoSQL, MongoDB | one history document per update | [history](../proof/phase1-local/logs/mongo-history.txt) |
| Redis caching | read-through cache refreshed by actors | [latency](../proof/phase1-local/screenshots/02-latency.png) |
| Maven, JUnit 5, Testcontainers, Gatling, CI | `pom.xml`, `tests/gatling`, GitHub Actions | [CI](../proof/phase1-local/screenshots/03-ci.png) |
| Docker, Kubernetes, Helm | `Dockerfile`, `charts/offer-hub`, kind | [kind run](../proof/phase1-local/screenshots/06-kind-helm.png) |
| Terraform, AKS, ACR, Event Hubs as Kafka, PostgreSQL Flexible Server, Cosmos DB, Azure Cache for Redis, Key Vault | `infra/`, `scripts/deploy.sh` | [resources](../proof/phase2-cloud/screenshots/04-cloud-resources.png) |
| Load and latency measurement | Gatling, 50 reads/s for 60 s | [cloud latency](../proof/phase2-cloud/screenshots/01-cloud-latency.png) |

## Results

- A burst of 5,000 offer updates is consumed to lag 0 in about 21 s locally and 23 s through Event Hubs; the database ends with 2,000 offers and one history document per update (7,000 after seed plus burst).
- Read latency, 50 requests per second for 60 s (3,000 requests, 0 failures): p95 20 ms on the local stack, p95 82 ms against the public AKS endpoint over the internet.
- After an actor eviction the next read comes from PostgreSQL and repopulates Redis; the read after that is a Redis hit again.

![Cloud latency](../proof/phase2-cloud/screenshots/01-cloud-latency.png)
![Kafka lag](../proof/phase1-local/screenshots/01-kafka-lag.png)
![Read path](../proof/phase1-local/screenshots/04-read-path.png)
![Cloud pods](../proof/phase2-cloud/screenshots/02-cloud-pods.png)

## What was hard

- **Consumer lag that lied.** My first lag check computed lag only for partitions with committed offsets, so a burst looked finished before the consumer had started. The check now compares every partition's end offset with its committed offset.
- **Subscription limits in the region.** AKS refused the usual small node size and PostgreSQL refused the smallest burstable SKU in this subscription and region. Deploy now uses the smallest AKS size the subscription allows and tries several PostgreSQL SKUs in order.
- **Cosmos DB connection strings carry no database name**, so Spring Data MongoDB failed at start-up in AKS until the database was set explicitly.
- **Image caching on nodes.** Re-pushing the same tag did not roll out; each deploy now uses a unique tag.
- **A chart bug the cloud run exposed.** `POST /orders` returned 500 in AKS because order-service called the offer Service on port 8080 while the Service listens on 80. Fixed in the chart and verified on kind; the cloud stack had already been destroyed, so there is no second cloud run of that call.
- **Testcontainers with a current Docker Engine** needed Testcontainers 2.x and a newer Kafka image for the tests.
- Akka 2.6.20 is used because later Akka versions are only on a token-protected repository.

## Cloud cost

The cloud stack lived about 1.5 hours (including a failed first apply). Estimated cost is roughly 1 to 3 USD: AKS node, PostgreSQL Flexible Server, Event Hubs Standard (1 unit), Azure Cache for Redis Basic C0, Cosmos DB serverless, a Basic registry and two public load balancer IPs. This is an estimate from list prices, not a billed amount.

## Reproduce

```bash
bash scripts/dev-up.sh && bash scripts/seed.sh && bash scripts/burst.sh 5000   # local
bash scripts/test-all.sh                                                         # unit, Testcontainers, helm, Gatling
bash scripts/deploy.sh && bash scripts/cloud-test.sh                             # Azure (az login first)
bash scripts/destroy.sh && bash scripts/verify-destroyed.sh
```
