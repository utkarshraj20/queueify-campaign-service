# HTTPS gateway for the AWS demo

This Caddy configuration is one building block for the single-machine demo; it does not deploy the application by itself. Set `QUEUEIFY_DOMAIN` to the hostname only (for example, `queueify-mailer.duckdns.org`). Once DNS points to the instance, Caddy can obtain and renew a Let's Encrypt certificate using the HTTP challenge. Caddy redirects other HTTP requests to HTTPS; it does not forward them to the application.

Requests to `/api` and `/api/*` go to the campaign service at `127.0.0.1:18080`, with their path preserved. Other HTTPS requests go to the frontend at `127.0.0.1:8080`. The Caddy admin API is disabled. These loopback addresses refer to Caddy's own network namespace: a deployment must place the gateway and upstreams in the same namespace, or adapt the upstream addresses. The processor, email service, database and Kafka must not be published to the internet.

Before enabling ingress, make sure the security group allows public IPv4 port 80 for certificate validation and redirects only, and allows port 443 only from the trusted IPv4 addresses chosen by the owner. Caddy does not implement that IP allowlist. Do not publish the upstream ports, the database or Kafka externally. The Terraform foundation defaults to closed ingress.

Persist Caddy's `/data` directory across restarts: it contains certificates and private keys and must be protected from unauthorized access. DNS must be updated if the instance's public IP changes. This configuration does not contain application credentials or DuckDNS tokens.

A deployment still needs a Compose definition, persistent storage, application configuration and secrets, an instance role with the required S3 access, and verification of certificate issuance and application behavior. The local test uses a temporary local certificate and stub upstreams; it does not verify public certificate issuance or the full stack.
