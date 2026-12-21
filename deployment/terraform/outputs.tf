output "instance_id" {
  description = "Instance identifier for Session Manager and operations."
  value       = aws_instance.demo.id
}

output "public_ip" {
  description = "Current public IPv4 address; it can change after stopping the instance."
  value       = aws_instance.demo.public_ip
}
