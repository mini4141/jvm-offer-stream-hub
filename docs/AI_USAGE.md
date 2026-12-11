# AI usage

Claude Code wrote most of the code, scripts and Terraform in this repository from `SPECS.md`. Every change was reviewed through running it: unit and Testcontainers tests, a local compose stack with a 5,000-update burst, a Gatling latency run, a Helm chart lint and a kind run, and in the cloud phase a deploy, smoke test and verified destroy. Bugs found this way (for example a consumer-lag check that reported 0 before the consumer had started) were fixed and covered by the proof runs.
