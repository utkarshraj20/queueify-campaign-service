data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "demo" {
  name               = "queueify-demo-ec2"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy_attachment" "session_manager" {
  role       = aws_iam_role.demo.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "demo" {
  name = "queueify-demo-ec2"
  role = aws_iam_role.demo.name
}

resource "aws_security_group" "demo" {
  name        = "queueify-demo-closed"
  description = "Queueify demo: closed by default; optional trusted-IP HTTPS"
  vpc_id      = var.vpc_id

  dynamic "ingress" {
    for_each = var.enable_public_ingress ? concat(
      [{ port = 80, cidr = "0.0.0.0/0", description = "HTTP-01 validation only; gateway must not serve the app over HTTP" }],
      [for cidr in var.trusted_https_ipv4_cidrs : { port = 443, cidr = cidr, description = "HTTPS from a trusted IPv4 address" }]
    ) : []

    content {
      from_port   = ingress.value.port
      to_port     = ingress.value.port
      protocol    = "tcp"
      cidr_blocks = [ingress.value.cidr]
      description = ingress.value.description
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Outbound access for package downloads, SSM, S3 and SMTP"
  }

  lifecycle {
    precondition {
      condition     = !var.enable_public_ingress || length(var.trusted_https_ipv4_cidrs) > 0
      error_message = "At least one trusted IPv4 /32 is required before public ingress can be enabled."
    }
  }

  tags = { Name = "queueify-demo-closed" }
}

resource "aws_instance" "demo" {
  ami                         = var.ami_id
  instance_type               = "m7i-flex.large"
  subnet_id                   = var.subnet_id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.demo.id]
  iam_instance_profile        = aws_iam_instance_profile.demo.name

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 40
    encrypted             = true
    delete_on_termination = false
  }

  tags = { Name = "queueify-demo" }
}
