output "arn" {
  value       = aws_lb_target_group.this.arn
  description = "The target group's ARN, for a listener rule forwarding to it."
}

output "name" {
  value       = aws_lb_target_group.this.name
  description = "The target group's name, which the TargetGroupBinding names."
}
