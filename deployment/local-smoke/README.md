# Local stack smoke test

This is a local-only connectivity exercise, not an AWS deployment. It starts
the frontend, three services, two fresh databases, an isolated Kafka broker,
and a reverse proxy. Kafka consumers, campaign dispatch, recovery, and SMTP are
disabled. It must not be used for real campaigns or internet-facing traffic.

The app images must already exist locally with the `:local` tags shown in
`compose.yaml`. The gateway is the only published port, bound to the Mac's
loopback at `127.0.0.1:18099`. Other containers share the gateway's network
namespace, so internal connections use loopback rather than crossing a network.
This exercises one possible single-machine layout; it does not provide isolation
between services or validate production TLS or AWS instance-role access.

Use a private environment file outside the repository with non-empty values for
`CAMPAIGN_DB_PASSWORD`, `CAMPAIGN_DB_ROOT_PASSWORD`, `PROCESSOR_DB_PASSWORD`,
`PROCESSOR_DB_ROOT_PASSWORD`, and `JWT_SECRET`. Use fresh, disposable values;
do not use real credentials. MySQL initializes credentials only for a new
volume. Never commit or share the environment file.

```sh
docker compose --env-file /private/path/to/smoke.env -p queueify-stack-smoke -f deployment/local-smoke/compose.yaml up -d --wait
docker compose --env-file /private/path/to/smoke.env -p queueify-stack-smoke -f deployment/local-smoke/compose.yaml ps
curl http://127.0.0.1:18099/
```

`up` may finish before the Java services are ready. The frontend can load but
the `/api` route only works after Campaign Service has started. `down` removes
the containers and network while keeping the three volumes; adding `--volumes`
permanently deletes the local smoke-test data. This exercise does not test S3,
Kafka consumption, email delivery, end-to-end workflows, HTTPS, or access gates.
The memory settings are initial smoke-test limits, not verified production sizing.
