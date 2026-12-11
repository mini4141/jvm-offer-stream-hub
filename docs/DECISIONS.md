# Decisions

- 2026-12-11 Maven runs from the distribution already cached in `~/.m2/wrapper` (3.9.15). `winget` has no Maven package; nothing new installed.
- 2026-12-11 Akka 2.6.20 (typed, Java API). Later Akka versions are only on a token-protected repository; 2.6.20 is on Maven Central and is the same library. Single node, no cluster.
- 2026-12-11 Spring Boot 3.4.5 for built-in structured JSON logging (`logging.structured.format.console=logstash`).
- 2026-12-11 Schema lives in `db/schema.sql` (compose init mount, Testcontainers init script, Helm pre-install Job in the cloud); Hibernate runs with `ddl-auto: validate`. Reason: SPECS asks for a schema migration job.
- 2026-12-11 Testcontainers 2.0.3 with `apache/kafka:4.0.0`: Docker Engine 29 rejects Testcontainers 1.x, and 2.x did not start `apache/kafka:3.9.0`. Compose uses 3.9.0.
- 2026-12-11 `POST /admin/burst` and `GET /admin/lag` are part of offer-service so the same burst and lag check run locally and against Event Hubs without Kafka CLI tools. No auth (out of scope, SPECS section 12).
- 2026-12-11 Gatling threshold is p95 under 100 ms on the local stack, set in `scripts/load-test.sh`.
- 2026-12-11 Screenshots of logs are rendered from the saved log files with headless Google Chrome via `playwright-core` (installed under gitignored `.local/pw`). Reason: reproducible, and no browser download.
- 2026-12-11 Both services share one PostgreSQL database (`offers`) with separate tables, to keep the cloud footprint to one small server.
- 2026-12-11 AKS node size `Standard_FX2ms_v2` (2 vCPU) instead of `Standard_B2s`: AKS rejected B2s for this subscription in southeastasia (its allowed list holds only FX and very large sizes). FX2ms_v2 is the smallest allowed size; quota 10 cores.
- 2026-12-11 PostgreSQL SKU: `B_Standard_B1ms` was refused ("SkuNotAvailable") in southeastasia for this subscription; `scripts/deploy.sh` tries the next SKUs in a fixed order.
- 2026-12-11 `spring.data.mongodb.database` is set explicitly (`offers`): the Cosmos DB connection string has no database name, which made offer-service fail to start in AKS.
