output "arn" {
  value       = local.present ? one(concat(aws_lb_listener_rule.this[*].arn, aws_lb_listener_rule.weighted[*].arn)) : null
  description = "The rule's ARN, or null while the load balancer is missing."
}

output "present" {
  value       = local.present
  description = "Whether the load balancer was found, and so whether the rule exists."
}
