output "name" {
  value       = aws_ecr_repository.this.name
  description = "The repository name, including the preview prefix where this is a preview repository."
}

output "arn" {
  value       = aws_ecr_repository.this.arn
  description = "The repository ARN, for IAM and repository policies that name it directly."
}

output "url" {
  value       = aws_ecr_repository.this.repository_url
  description = "The repository URL, which is what a manifest or a task definition refers to an image by."
}

output "registry_id" {
  value       = aws_ecr_repository.this.registry_id
  description = "The account ID the registry belongs to."
}
