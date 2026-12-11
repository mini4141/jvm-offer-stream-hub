# Progress

Started 2026-12-11. Cloud start time: 2026-12-11T09:40:02Z (first Terraform apply).

## Disk baseline (before Phase 0, 2026-12-11)

- Free on C: 35.3 GB. `docker system df`: 3 images 2.84 GB, 3 containers, 10 volumes 444 MB, build cache 0.
- Containers: `roblox-trend-analytics-postgres-1`, `casebook-embeddings`, `casebook-vector-db`. Networks: bridge, host, none, kind, `casebook_default`, `roblox-trend-analytics_default`. Kind clusters: none.
- Caches: `~/.m2` 437 MB; Playwright browsers already installed (this project reuses the installed Google Chrome, downloads none).

## Phase 0: scaffold
- [x] Layout per SPECS section 4, README, DECISIONS, AI_USAGE, .gitignore, .gitattributes, .env.example, CI workflow

## Phase 1: local
- [x] F1 offer ingest (Kafka to PostgreSQL, MongoDB history, Akka actor)
- [x] F2 hot offer cache (Redis, actor, PostgreSQL read path)
- [x] F3 orders (REST price lookup, `orders.created` event)
- [x] F4 Gatling read run (p95 16 ms against a 100 ms threshold)
- [x] Unit and Testcontainers tests green, Helm chart lint, kind run
- [x] `scripts/capture-proof.sh phase1` run (burst, counts, read path, orders, tests, kind), proof index complete
- [x] CI green on `main`
- [x] `proof/phase1-local/screenshots/01-kafka-lag.png`, `02-latency.png`, `03-ci.png`

## Requirement coverage (SPECS section 2)
- [x] Java services, Spring Boot, microservices
- [x] Kafka producers and consumers
- [x] Akka actors
- [x] SQL with JPA, PostgreSQL
- [x] MongoDB
- [x] Redis cache
- [x] Maven, CI/CD
- [x] Docker, Kubernetes, Helm
- [x] Terraform on Azure, Event Hubs as Kafka
- [x] Load and latency measurement

## Phase 2: cloud (Azure)
- [x] `infra/` Terraform, `scripts/deploy.sh`, `scripts/destroy.sh`, `scripts/verify-destroyed.sh`
- [x] `phase2-cloud/screenshots/01-cloud-latency.png`, `02-cloud-pods.png`
- [x] `phase2-cloud/logs/cloud-burst.txt`, `resources.txt`
- Partial: `POST /orders` returned 500 in the cloud (chart used port 8080 for a Service on port 80). Fixed in the chart and verified on kind; no second cloud run (2-hour window).

## Phase 3: destroy
- [x] `destroy.sh` run, `verify-destroyed.txt` clean (cloud alive 2026-12-11 09:40Z to 11:09Z)

## Phase 4: write-up
- [x] `docs/PORTFOLIO.md`, README final
- [x] Disk check 2026-12-11: free 33.7 GB vs baseline 35.3 GB (1.6 GB lower, inside the 2 GB margin); Docker back to 3 images, 10 volumes, no kind cluster; `~/.m2` back to 437 MB; build output and local state removed
