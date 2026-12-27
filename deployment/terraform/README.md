# Terraform learning foundation

This is an incomplete, closed foundation for the proposed Sydney demo. It does
not install Docker or Queueify, configure HTTPS, grant S3 permissions, create a
backup, or open web access. **Do not apply it yet.** Those items and the full
application setup need review and testing first. Creating the instance and disk
consumes AWS Free-plan credits and can exhaust the account's allowance.

The configuration describes an encrypted 40 GiB gp3 root disk, an 8 GiB EC2
instance, a security group with no inbound rules by default, and an EC2 role with AWS's
Session Manager managed policy. SSM also requires a working agent and network
path; its function must be verified. The root disk is intentionally retained
when the instance is terminated, so it can continue consuming credits until
explicitly deleted. It is not a backup. The instance's public IP can change
after stopping and starting; Duck DNS would need updating.

The optional `enable_public_ingress` setting remains `false` by default. When
enabled with at least one `trusted_https_ipv4_cidrs` entry, it permits HTTPS
(port 443) only from those individual IPv4 addresses (`/32`). It also permits
HTTP (port 80) from any IPv4 address for Let's Encrypt HTTP-01 validation. The
security group cannot limit HTTP by URL: the future gateway must answer only
the certificate challenge or redirect to HTTPS on port 80, and must never serve
application pages or API traffic over HTTP. Public ingress is not ready to be
enabled until that gateway is implemented and verified. IPv6 is not opened by
these rules. Interviewers' changing IP addresses need allowlist updates.

The configuration deliberately does not choose AMIs or account-specific VPC
and subnet IDs automatically. Review and supply them at plan time, and verify
that the account, subnet, architecture, Free-plan eligibility and costs are
correct. Never put secrets in variables, Terraform state, or EC2 user data.

Once Terraform and AWS credentials are available locally, these commands are
read-only with respect to AWS infrastructure:

```sh
terraform init
terraform fmt -check
terraform validate
terraform plan
```

`init` downloads the AWS provider; `fmt` checks formatting; `validate` checks
configuration structure; `plan` reads AWS and previews changes without
creating resources. Terraform prompts for the required account, VPC, subnet,
and AMI values. Plan output and local state can contain sensitive information;
keep them private and never commit them. Do not run `terraform apply` until
the complete configuration, backup plan, costs and exact plan are reviewed and
the user explicitly approves provisioning.
