output "policy_arns" {
  value = concat(
    aws_iam_policy.write[*].arn,
    aws_iam_policy.registry_write[*].arn,
    aws_iam_policy.bucket_write[*].arn,
    aws_iam_policy.cache_write[*].arn,
    aws_iam_policy.dns_write[*].arn,
  )
  description = "The policies to attach to the role Splable assumes: every one made here but the boundary."
}

output "boundary_arn" {
  value       = one(aws_iam_policy.boundary[*].arn)
  description = "SplableBoundary's ARN, or null without write. Splable puts it on the roles it makes; it is not attached to Splable's own."
}
