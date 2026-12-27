mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  aws_account_id = "123456789012"
  vpc_id         = "vpc-0123456789abcdef0"
  subnet_id      = "subnet-0123456789abcdef0"
  ami_id         = "ami-0123456789abcdef0"
}

run "closed_by_default" {
  command = apply

  assert {
    condition     = length(aws_security_group.demo.ingress) == 0
    error_message = "Inbound access must be closed by default."
  }
}

run "reject_public_access_without_allowlist" {
  command = plan

  variables {
    enable_public_ingress = true
  }

  expect_failures = [aws_security_group.demo]
}

run "reject_broad_https_range" {
  command = plan

  variables {
    enable_public_ingress    = true
    trusted_https_ipv4_cidrs = ["0.0.0.0/0"]
  }

  expect_failures = [var.trusted_https_ipv4_cidrs]
}

run "allow_only_approved_https_ip" {
  command = plan

  variables {
    enable_public_ingress    = true
    trusted_https_ipv4_cidrs = ["203.0.113.12/32"]
  }

  assert {
    condition = length([
      for rule in aws_security_group.demo.ingress : rule
      if rule.from_port == 443 && contains(rule.cidr_blocks, "203.0.113.12/32")
    ]) == 1
    error_message = "HTTPS must be limited to the approved address."
  }

  assert {
    condition = length([
      for rule in aws_security_group.demo.ingress : rule
      if rule.from_port == 443 && contains(rule.cidr_blocks, "0.0.0.0/0")
    ]) == 0
    error_message = "HTTPS must not be open to all IPv4 addresses."
  }

  assert {
    condition = length([
      for rule in aws_security_group.demo.ingress : rule
      if rule.from_port == 80 && contains(rule.cidr_blocks, "0.0.0.0/0")
    ]) == 1
    error_message = "HTTP-01 validation needs public port 80."
  }
}
