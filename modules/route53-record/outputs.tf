output "fqdn" {
  value       = local.present ? aws_route53_record.this[0].fqdn : null
  description = "The record's name, or null while the load balancer is missing."
}

output "present" {
  value       = local.present
  description = "Whether the load balancer was found, and so whether the record exists."
}
