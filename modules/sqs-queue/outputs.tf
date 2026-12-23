output "url" {
  value       = aws_sqs_queue.this.url
  description = "The queue's URL, which a pod sends to and receives from."
}

output "arn" {
  value       = aws_sqs_queue.this.arn
  description = "The queue's ARN, for a role's grant to use it."
}

output "name" {
  value       = aws_sqs_queue.this.name
  description = "The queue's name."
}

output "dead_letter_arn" {
  value       = var.dead_letter_name == "" ? null : aws_sqs_queue.dead_letter[0].arn
  description = "The dead-letter queue's ARN, or null without one."
}

output "dead_letter_url" {
  value       = var.dead_letter_name == "" ? null : aws_sqs_queue.dead_letter[0].url
  description = "The dead-letter queue's URL, or null without one."
}
