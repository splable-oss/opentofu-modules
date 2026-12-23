output "name" {
  value       = aws_s3_bucket.this.id
  description = "The bucket's name, which a pod reads and writes by."
}

output "arn" {
  value       = aws_s3_bucket.this.arn
  description = "The bucket's ARN, for a role's grant to use it and its objects."
}

output "regional_domain_name" {
  value       = aws_s3_bucket.this.bucket_regional_domain_name
  description = "The bucket's regional domain name, for addressing it over HTTPS."
}
