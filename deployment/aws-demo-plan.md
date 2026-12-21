# Queueify single-machine AWS demo plan

This is a proposal for review, not a deployment or production architecture.
Do not run Terraform apply, create AWS resources, publish images, or send email
based only on this document.

## Goal and boundaries

Run the integrated frontend, Campaign Service, Processor, Email Service, Kafka,
and two separate MySQL databases on one EC2 instance in `ap-southeast-2`.
The intended public hostname is `queueify-mailer.duckdns.org`. HTTPS must be
working before anyone uses the public endpoint. An access gate is required
because existing ownership checks are incomplete; use only disposable demo
accounts and data. Test that the gate remains effective when application API
requests carry their own bearer tokens before exposing the site.

This is a single point of failure, without high availability. A `SENT` result
means SMTP accepted the message, not that an inbox received it. Existing
uncertain-delivery recovery is manual; do not automatically resend or replay.

## Proposed AWS resources

- One Linux `m7i-flex.large` instance (2 vCPUs, 8 GiB RAM), subject to actual
  availability and local performance testing. One 40 GiB gp3 EBS root volume
  holds the OS and persistent Docker volumes. Data on this disk is not a backup.
- One public IPv4 address. A security group allows inbound TCP 80 and 443 only;
  administration should use Systems Manager Session Manager if account and
  instance prerequisites work, rather than opening SSH to the internet.
- An instance role with narrowly scoped S3 permissions for the demo prefix in
  the existing Sydney bucket. All containers on one host share the host trust
  boundary; an instance role is not per-service isolation on this design.
- Terraform files and a reviewed `terraform plan` for the resources. Keep state
  private: Terraform state can contain sensitive information. No application
  passwords or credential keys belong in Terraform code, state, or user data.

## Application layout

Build versioned images from the integrated frontend branch and the three
service repositories. A reverse proxy terminates HTTPS, serves the frontend,
routes `/api` to Campaign Service, and applies the access gate. Kafka and both
databases have persistent, separate storage and are not public. Only the proxy
accepts internet connections.

Internal service HTTP carries bearer tokens and credentials. It must use TLS
when it crosses the loopback boundary. One approach to evaluate on Linux is
host-networked containers with internal listeners explicitly bound to loopback;
another is authenticated TLS on a private container network. Validate the chosen
approach, including database and Kafka listener bindings, before deployment.
The current local learning Compose files are not safe cloud configurations.

Use separate non-root database users and strong, generated runtime secrets for
the database, JWT signing, service tokens, and credential encryption. Existing
encrypted sender records require their original encryption key; do not replace
that key without a deliberate migration. Never expose secrets in browser assets,
Kafka messages, source control, build arguments, shell output, or a PR.
Confirm the previously exposed AWS credentials were rotated before relying on
them. An instance role avoids placing long-lived AWS keys on the server.

## DNS, TLS, and demo controls

After an instance is approved and created, point the Duck DNS hostname to its
public address. A certificate authority must be able to validate the hostname
before the proxy can serve HTTPS. Do not put the Duck DNS token in a repository
or share it in chat. Decide how to update DNS if the public address changes.

Keep SMTP and Kafka consumers disabled during initial startup and smoke tests.
Any live email test requires a separate explicit instruction and a controlled
recipient. Do not point a new broker at old consumer offsets or replay local
campaigns. Restrict public access until the gate, HTTPS, and health checks pass.

## Credit use and data protection

As checked on 21 December 2026, the connected Free-plan account had about $100
in credits and a plan expiry of 6 April 2027 in Asia/Kolkata, or earlier if
credits are exhausted. Sydney list prices for an always-on instance, 40 GiB
gp3, and one IPv4 address are roughly $95 per 730 hours before S3, transfer,
backups, taxes, and other usage. Free-plan eligibility is not a permanent free
allowance. Recheck the balance, applicable charges, and capacity before launch.

AWS says a Free-plan account closes when its credits or plan expire. The
existing campaign-assets bucket is in this account. Establish and verify a
backup and recovery plan for S3 objects, database data, and necessary keys
before deployment, monitor credits, and stop well before exhaustion. No paid
plan upgrade or paid infrastructure is authorized by this proposal.

## Before provisioning

1. Review the resource plan, expected credit burn, public access model, and
   backup destination with the user; agree on an explicit spending boundary.
2. Assemble the full stack and validate startup, persistence, frontend/API
   routing, TLS, access gate, disabled email, logs, and cleanup locally or in a
   non-public test environment.
3. Prepare and review Terraform configuration and its exact plan, including
   region, instance, disk, network, role, and anticipated cost.
4. Obtain the user's approval for the concrete architecture and resources
   before applying any cloud changes. Do not auto-merge deployment PRs.
