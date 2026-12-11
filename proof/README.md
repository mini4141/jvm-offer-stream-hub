# Proof index

Each line: artifact, what it proves.

## Phase 1: local (Docker Compose, kind)

- `phase1-local/screenshots/01-kafka-lag.png`: consumer lag during a 5,000-update burst falling to 0
- `phase1-local/screenshots/02-latency.png`: Gatling report, 50 reads per second for 60 s, p95 20 ms against a 100 ms threshold, 0 failures
- `phase1-local/screenshots/03-ci.png`: GitHub Actions run green on `main`
- `phase1-local/screenshots/04-read-path.png`: second read served from Redis, then PostgreSQL after an actor eviction, then Redis again
- `phase1-local/screenshots/05-order-flow.png`: order created from the offer price and the event on `orders.created`
- `phase1-local/screenshots/06-kind-helm.png`: the Helm chart running on kind, burst consumed, offer served
- `phase1-local/logs/burst-lag.txt`, `seed.txt`: burst and lag polling
- `phase1-local/logs/ingest-counts.txt`: 2,000 offer rows in PostgreSQL, 7,000 history documents in MongoDB (2,000 seed + 5,000 burst)
- `phase1-local/logs/mongo-history.txt`: history documents for one offer
- `phase1-local/logs/actor-eviction.txt`: X-Source per read and the actor eviction log line
- `phase1-local/logs/order-flow.txt`: POST and GET of an order and the Kafka event
- `phase1-local/logs/tests-java.txt`: JUnit and Testcontainers results (Kafka, PostgreSQL, MongoDB, Redis)
- `phase1-local/logs/helm-lint.txt`, `kind-helm.txt`: chart lint and the kind run
- `phase1-local/logs/structured-log-sample.txt`: JSON logs to stdout
- `phase1-local/tests/`: Maven log, JUnit XML, Gatling log and HTML report
