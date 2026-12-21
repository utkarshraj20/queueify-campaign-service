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
