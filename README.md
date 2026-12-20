# Queueify Campaign Service

Queueify Campaign Service is responsible for managing users, sender email accounts, campaigns, and campaign execution workflows for the Queueify platform.

## Features

* User authentication using JWT
* Sender email account management
* Campaign creation and management
* CSV upload support
* Campaign execution
* Kafka integration for email processing
* Retry mechanism and failure handling
* Campaign progress tracking

## Tech Stack

* Java 21
* Spring Boot 3
* Spring Security
* Spring Data JPA
* MySQL
* Flyway
* Docker
* Apache Kafka
* Maven

## Prerequisites

* Java 21
* Docker
* Maven

## Running Locally

### Build the application image

From this repository, run:

```bash
docker build -t queueify-campaign-service:local .
```

The final `.` gives Docker the build context (the files available to the build).
The `.dockerignore` allowlist limits that context to the Maven project file and
application source; private environment files and local build output are not
included. The image builds the application with Java 21 and runs it as a
non-root user. Image builds skip tests; run `./mvnw -B verify` separately.

The image is only this service, not the complete Queueify stack. Running it
requires a reachable MySQL database and appropriate runtime configuration;
the full workflow also needs Kafka, S3 and the other services. Do not put
credentials in the image or pass them as Docker build arguments. A shared
Compose setup for the full workflow and deployment-specific configuration will
be added separately.

### Learn with Campaign Service and MySQL in containers

This isolated example starts only Campaign Service and a fresh MySQL database.
It uses disposable example passwords and the application's development JWT
default. Keep it on your own machine; it is not a secure deployment setup.
It does not connect to the existing demo database, enable campaign processing,
or configure email delivery.

```bash
docker compose -p queueify-learning -f compose.learning.yaml up --build -d
docker compose -p queueify-learning -f compose.learning.yaml ps
curl http://127.0.0.1:18090/actuator/health
```

`-f` selects the learning configuration and `-p` gives its containers, network,
and volume a separate project name. `up --build -d` builds the image if needed,
starts the containers, and leaves them running in the background. The service
can take a little time to start after MySQL becomes healthy; retry the health
request if it is not ready yet. Port 18090 must be available on your computer.

Compose creates a private network. The hostname `database` in the JDBC URL is
the database service name on that network; inside a container, `localhost`
means that container itself. MySQL has no published host port in this example.
The named volume preserves its data when the containers are stopped or removed.

To see application logs or stop the example without deleting its data:

```bash
docker compose -p queueify-learning -f compose.learning.yaml logs --tail=100 campaign
docker compose -p queueify-learning -f compose.learning.yaml down
```

To permanently delete the learning database as well, add `--volumes` to the
`down` command. Only do that when you no longer need its data.

### Start MySQL

```bash
docker compose up -d
```

### Run the application

```bash
mvn spring-boot:run
```

The service starts on:

```
http://localhost:8080
```

## Database Migration

Flyway is used for database schema management.

Migration files are located under:

```
src/main/resources/db/migration
```

## Project Structure

```
src/main/java/com/queueify/campaignservice

config/
controller/
dto/
entity/
enums/
exception/
repository/
security/
service/
util/
```

## Future Enhancements

* Multiple sender email accounts
* Campaign processor
* Kafka producer integration
* Retry mechanism
* Dashboard APIs
* Observability and metrics
* Pause and resume campaigns

## License

This project is for learning and portfolio purposes.


## Internal campaign delivery context (KAN-68)

Disabled by default. CAMPAIGN_CONTEXT_API_ENABLED=true enables the read-only endpoint and
requires QUEUEIFY_INTERNAL_CAMPAIGN_TOKEN (a random 32–256 character URL-safe service token).
Use the same campaign token in Email Service. It is distinct from user JWTs, AWS keys and the
Processor task-lookup token. Do not expose it in frontend code, Kafka, URLs or committed files.
Remote deployments require TLS termination and network restrictions.

GET /internal/v1/campaigns/{campaignId}/delivery-context requires the campaign service bearer token.
A dedicated stateless Spring Security chain handles /internal/**: user JWTs are not accepted,
only this GET route is authorized, and the shared token grants no access to normal user APIs.
Internal routes remain denied when the flag is off. Existing user JWT security is retained.

The response includes campaignId, userId, subject, templateUri and senderEmailAccountId only,
with Cache-Control: no-store. The campaign must be RUNNING, its sender ACTIVE and owned by the
same user, and its template reference must use the configured S3 bucket and owner prefix.
Unknown campaigns return 404; ineligible campaigns return 409; invalid IDs return 400.

This is a point-in-time metadata read, not a delivery claim. No sender credential is returned,
no status/counter changes occur, and no template file is downloaded by this endpoint.
Email Service loads the referenced file separately. Provider credential access, durable delivery
ownership/results, rendering and sending remain subsequent increments.

### Sender credential encryption primitive (KAN-68)

`CredentialCipher` provides a versioned `qcred:v1:` AES-256-GCM envelope using a
fresh random 12-byte nonce per encryption and a 128-bit authentication tag.
The owner user ID and credential purpose are authenticated alongside the data;
moving an envelope to a different user fails decryption. This does not bind an
envelope to an individual sender account within that user.

The constructor requires a Base64-encoded 32-byte key supplied externally. No
key is embedded, generated at startup, or configured by default. Password input
is limited to 256 UTF-8 bytes so envelopes fit the existing 512-character column.
Unknown versions, plaintext values, wrong keys and tampered envelopes fail closed.
Errors omit credential values and underlying cryptographic exception details.

Account APP_PASSWORD create/update writes can now use this cipher through the
opt-in configuration below. No existing database values are migrated and no
credential endpoint is exposed. Key lifecycle and explicitly replacing existing
credentials remain necessary. Retain the encryption key securely;
losing it prevents decryption. Java Strings cannot be reliably erased from memory.

### Enable encrypted app-password writes

Set `CREDENTIAL_ENCRYPTION_ENABLED=true` and provide
`QUEUEIFY_CREDENTIAL_ENCRYPTION_KEY` as a Base64-encoded random 32-byte key from
your secret storage. Enabled mode refuses startup if the key is missing or invalid.
Keep the same key across restarts; changing it cannot decrypt old envelopes.
No key rotation or automatic migration is implemented.

Default `false` retains legacy unencrypted writes for rollout compatibility;
storage is **not encrypted** in this mode. After enabling, create/update requests
for APP_PASSWORD encrypt before saving. The legacy JSON name
`encryptedAppPassword` still means the user-supplied plaintext app password;
server `qcred:` envelopes are rejected as input in both modes. Existing rows
remain unchanged until the user re-enters a password through an update.
Disabling encryption again resumes plaintext writes, so leave it enabled once
adopted. List/get responses continue to omit the credential field.

This setting covers APP_PASSWORD only. Existing OAUTH/metadata behavior is
unchanged and is not a supported encrypted OAuth credential flow. No delivery
credential read API is available yet.

### Internal Gmail sender credentials (KAN-68)

`GET /internal/v1/campaigns/{campaignId}/sender-credentials` is available only
when both `CAMPAIGN_CONTEXT_API_ENABLED=true` and
`CAMPAIGN_SENDER_CREDENTIALS_ENABLED=true`. It uses the existing internal
`QUEUEIFY_INTERNAL_CAMPAIGN_TOKEN`, not user JWTs. Enabling this route also
requires `CREDENTIAL_ENCRYPTION_ENABLED=true` and its valid key; otherwise
startup fails because the cipher is unavailable. All flags default off.

The endpoint returns campaign/user/sender IDs, sender address, provider, auth
type and decrypted appPassword, with no-store headers. It resolves the sender
through the campaign, requires RUNNING/ACTIVE and matching ownership, and
supports GMAIL + APP_PASSWORD only. Missing campaign returns 404; ineligible,
legacy plaintext, corrupt or wrong-key credentials return 409 without details.
Re-enter old passwords through account update with encryption enabled first.

Use TLS outside direct loopback development. Cleartext non-loopback requests
and cleartext requests bearing Forwarded/X-Forwarded headers are rejected.
Do not expose this route publicly or enable request/response body logging;
configure proxies/APM to exclude its secret response. The internal token now
grants credential access when this flag is enabled, so distribute it only to
Email Service. The checks are a read-time snapshot, not a delivery claim or
atomic guarantee that a campaign stays RUNNING during a later SMTP send.
Email Service does not call this endpoint yet. OAuth/custom SMTP are unsupported.

### Campaign progress and completion (KAN-50)

Set CAMPAIGN_PROGRESS_ENABLED=true, PROCESSOR_BASE_URL and
QUEUEIFY_INTERNAL_TASK_TOKEN. Processor's task API must be enabled. Campaign
Service polls immutable start-event run IDs, in rotating batches of 100 every
5 seconds, then updates a local projection in a separate short transaction.
The existing campaign GET/list responses expose the projected counts/status.
No network call is made while holding the campaign row lock.

READY preparation makes the CSV's actual valid row count authoritative. SENT
counts mean provider acceptance. A campaign becomes COMPLETED only when every
prepared task is SENT, or COMPLETED_WITH_FAILURES when all are SENT/FAILED and
at least one failed. Uncertain/unfinished tasks cannot complete a campaign.
BLOCKED/FAILED preparation becomes a visible campaign failure. Replayed or
older snapshots cannot double-count, reduce counters or reopen a completed
campaign. Missing/not-yet-created runs and dependency failures are retried on
later polls; no projection acknowledgement can be lost permanently. Progress
is eventually consistent, not a distributed transaction with sending.

### Controlled local demo

Build all three services with ./mvnw -B verify and install frontend dependencies.
The existing frontend creation/start PR and KAN-50 frontend progress PR must be
merged before using the updated UI. Configure a private shell env file (never
commit it) with AWS_REGION, QUEUEIFY_S3_BUCKET, AWS_PROFILE or AWS access keys,
QUEUEIFY_DEMO_ID, QUEUEIFY_DEMO_DB_PASSWORD, QUEUEIFY_CREDENTIAL_ENCRYPTION_KEY
(Base64 random 32 bytes), and both internal tokens (32–256 URL-safe characters).
Retain these keys across restarts. Use a Gmail app password when creating a sender;
the request field encryptedAppPassword carries the user-entered value.

Run `./scripts/start-local-demo.sh ~/.config/queueify/demo.env`. It uses dedicated
MySQL databases on 13306/13307, topics/groups and S3 prefix keyed by DEMO_ID,
backend ports 18080–18082 and frontend 15173. It reuses/starts only the existing
local Kafka service, never scans the original databases for pending campaigns.
No email is sent until a campaign is explicitly started. Ctrl+C stops its app
processes and retains demo state; it never stops unrelated processes or deletes
data. The only disabled health check is Campaign Service's unused legacy global
mail sender, since Gmail delivery uses Email Service's per-account credentials.

For the first live test, use a one-row CSV with exact header email plus optional
Name, and a template such as <p>Hello {{Name}}</p>. Use only an authorised test
recipient. Confirm terminal campaign status and 1 accepted/0 failed, then confirm
inbox receipt separately. Do not blindly restart or resend uncertain work.
Gmail-only delivery and manual reconciliation remain the MVP limits; operator
reconciliation is tracked in KAN-69. No live AWS/Gmail success is claimed by
the automated fixture tests.
