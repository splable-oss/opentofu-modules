output "policy_arns" {
  value = merge(
    { for p in aws_iam_policy.write : "SplableWrite" => p.arn },
    { for p in aws_iam_policy.cache_write : "SplableCacheWrite" => p.arn },
    { for p in aws_iam_policy.bucket_write : "SplableBucketWrite" => p.arn },
    { for p in aws_iam_policy.dns_write : "SplableDnsWrite" => p.arn },
    { for p in aws_iam_policy.registry_write : "SplableRegistryWrite" => p.arn },
  )
  description = "The policies to attach to the role Splable assumes, by name: every one made here but the boundary."
}

output "boundary_arn" {
  value       = one(aws_iam_policy.boundary[*].arn)
  description = "SplableBoundary's ARN, or null without write. Splable puts it on the roles it makes; it is not attached to Splable's own."
}
