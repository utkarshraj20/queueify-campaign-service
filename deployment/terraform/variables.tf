variable "aws_account_id" {
  description = "The intended 12-digit AWS account ID; prevents use in a different account."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "Enter a 12-digit AWS account ID."
  }
}

variable "vpc_id" {
  description = "Existing VPC ID in ap-southeast-2."
  type        = string
}

variable "subnet_id" {
  description = "Existing public subnet ID in the chosen VPC."
  type        = string
}

variable "ami_id" {
  description = "Reviewed x86_64 Amazon Linux 2023 AMI ID in ap-southeast-2."
  type        = string
}

variable "enable_public_ingress" {
  description = "Enable HTTP certificate validation and trusted-IP HTTPS only after the gateway is ready."
  type        = bool
  default     = false
}

variable "trusted_https_ipv4_cidrs" {
  description = "Individual trusted public IPv4 addresses in /32 CIDR notation."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for cidr in var.trusted_https_ipv4_cidrs : can(cidrnetmask(cidr)) && endswith(cidr, "/32")])
    error_message = "Use individual IPv4 addresses in /32 CIDR notation."
  }
}
