output "role_arn" {
  value       = aws_iam_role.this.arn
  description = "The role's ARN, under /splable/."
}

output "role_name" {
  value       = aws_iam_role.this.name
  description = "The role's name."
}

output "association_id" {
  value       = one(aws_eks_pod_identity_association.this[*].association_id)
  description = "The Pod Identity association's ID, or null while associate is off."
}
