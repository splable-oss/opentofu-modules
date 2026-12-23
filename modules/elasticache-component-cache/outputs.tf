output "name" {
  value       = aws_elasticache_serverless_cache.this.name
  description = "The cache's name, which a pod signs its IAM auth token for."
}

output "arn" {
  value       = aws_elasticache_serverless_cache.this.arn
  description = "The cache's ARN, for a role's grant to connect to it."
}

output "address" {
  value       = aws_elasticache_serverless_cache.this.endpoint[0].address
  description = "The cache's endpoint, which a pod connects to over TLS."
}

output "port" {
  value       = aws_elasticache_serverless_cache.this.endpoint[0].port
  description = "The endpoint's port, for reads and writes."
}

output "reader_port" {
  value       = aws_elasticache_serverless_cache.this.reader_endpoint[0].port
  description = "The port on the same address for reads that may lag the writes."
}

output "user" {
  value       = aws_elasticache_user.this.user_id
  description = "The user a pod connects as, and signs its token for."
}

output "user_arn" {
  value       = aws_elasticache_user.this.arn
  description = "The user's ARN, which a role's grant to connect names with the cache's."
}
