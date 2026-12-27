# Draft single-machine stack

This Compose file assembles the gateway, frontend, three services, Kafka and two MySQL databases for **initial testing only**. It is not yet approved for deployment: the complete stack has not been started or validated, its memory settings are estimates, and the Terraform instance has no S3 permissions or Docker setup. Campaign dispatch, consumers, recovery and email delivery are disabled, so this configuration cannot run an email campaign.

The gateway publishes ports 80 and 443 on the host. Before starting it, configure the EC2 security group so port 80 is public only for certificate validation and redirects, and port 443 is limited to the owner's trusted IPv4 addresses. See `../gateway/README.md`. Point the hostname to the instance only after provisioning; public certificate issuance still needs testing. Do not publish any other ports. The other services share the gateway network namespace, so their loopback traffic stays within that namespace; this is one trust boundary, not isolation between containers.

The four application image references must be explicitly supplied as `CAMPAIGN_IMAGE`, `PROCESSOR_IMAGE`, `EMAIL_IMAGE` and `FRONTEND_IMAGE`. Build compatible Linux images from reviewed, integrated revisions and use immutable image digests; the frontend must include the campaign processing flow. The Compose file does not build or publish them. Infrastructure images are version tagged and should also be reviewed and pinned by digest before deployment.

Provide `QUEUEIFY_DOMAIN`, `AWS_REGION`, `QUEUEIFY_S3_BUCKET`, `QUEUEIFY_S3_BASE_PREFIX`, `CAMPAIGN_DB_PASSWORD`, `CAMPAIGN_DB_ROOT_PASSWORD`, `PROCESSOR_DB_PASSWORD`, `PROCESSOR_DB_ROOT_PASSWORD`, and `JWT_SECRET` in a private environment file outside the repository. Use strong generated values, and keep the file accessible only to the operator. MySQL credentials are used only when initializing empty volumes; changing an environment variable does not update an existing database password. Never commit secrets. Protect Docker access: container environment variables are visible to Docker administrators.

Named volumes preserve MySQL, Kafka and Caddy data across container recreation, but are not backups. Caddy's data volume includes private keys. Existing sender records need their original credential-encryption key; do not replace it without a migration. Decide and verify backups for S3, databases and required keys before deployment.

The EC2 instance profile currently has no S3 policy. Also, the Terraform foundation requires IMDSv2 with a response hop limit of 1; Docker bridge networking can prevent a container from receiving the metadata token response. Resolve and review the instance-role access model and its security implications before enabling S3; do not insert long-lived AWS keys into the image or Compose file. The host and containers share a security boundary.

Before deployment, review image provenance, the exact Compose configuration, startup and persistence, instance-role S3 access, HTTPS and IP restrictions, resource usage, DNS, credentials and recovery. The user must approve the final AWS plan and costs before provisioning. Live email requires a separate explicit instruction and a controlled recipient.

Containers are configured to restart after a host reboot. Because the other containers join the gateway's network namespace, recreating the gateway can require recreating its dependent containers as well; verify a complete stack restart during testing. Do not remove named volumes when restarting.

## Preflight checks

Run this check using a private environment file before an initial test. It inspects the rendered configuration without starting containers or printing its values. It checks the expected services, published ports, shared network namespace, and disabled workflows; it does not prove the application is secure or functional. Run from the repository root:

```sh
set -o pipefail
docker compose --env-file /private/path/to/demo.env -f deployment/aws-demo/compose.yaml config --format json | python3 deployment/aws-demo/check-compose.py
```

A successful result does not check AWS security-group rules, DNS, TLS issuance, image provenance, backups, IAM permissions, listener bindings, or available memory. Validate those separately before exposure. Compose can display private values on errors or when invoked without the pipe, so keep terminal output private.

## S3 role analysis

The campaign service uses the Java AWS SDK's default credential chain. The IAM Policy Autopilot analyzer supports Java SDK v2 and can generate a baseline without uploading a policy:

```sh
uvx iam-policy-autopilot@latest generate-policies \
  "$PWD/src/main/java/com/queueify/campaignservice/storage/S3StorageService.java" \
  "$PWD/src/main/java/com/queueify/campaignservice/config/S3Config.java" \
  --region ap-southeast-2 --account 035409784239 \
  --tf-dir "$PWD/deployment/terraform" --service-hints s3 --pretty
```

The baseline generated on 28 December 2026 included wildcard S3 resources and extra KMS, Object Lambda, ACL, and retention permissions. It is **too broad to attach** to this demo role. Before launch, derive and review a narrowly scoped policy for the intended bucket and demo prefix, account for the actual bucket encryption, and validate allowed and denied operations. Do not overwrite or delete existing objects for testing. Confirm IMDSv2 access from the container and understand that increasing the metadata response hop limit can expose the instance role to other containers on the host. Never upload or apply the broad generated baseline.

## Building application images

The proposed `m7i-flex.large` uses x86-64 (`linux/amd64`). Images built on an Apple Silicon Mac may otherwise be ARM images and fail on that instance. `build-images.sh` accepts the paths of four local Git repositories and a full, reviewed commit ID for each. It exports only committed files into temporary build contexts and builds images sequentially for `linux/amd64`; it does not publish images or modify the repositories. It prints each local image ID, which can be used as an immutable local Compose image reference after the images are transferred to the target host. Image IDs are not registry digests and must exist on that host.

```sh
deployment/aws-demo/build-images.sh \
  /path/to/campaign-service CAMPAIGN_COMMIT \
  /path/to/campaign-processor PROCESSOR_COMMIT \
  /path/to/email-service EMAIL_COMMIT \
  /path/to/integrated-frontend FRONTEND_COMMIT
```

Replace each placeholder with a full 40-character Git commit ID. Verify the selected revisions together, including the integrated frontend branch, before building. The script requires Docker Buildx and sufficient disk and memory; emulated builds on Apple Silicon can be slow. It has not yet been exercised with real builds, and building images does not test the full stack. A reviewed image-transfer method, target-host verification and startup test are still required. Avoid running the builds while available Docker memory is low or existing containers are sensitive to resource pressure.
