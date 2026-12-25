# The IAM policies that say what Splable may change in an AWS account, and the
# permissions boundary on every role it makes there.
#
# **They act only for a session tagged for writing.** Every statement that
# changes something requires splable-access=write on the session. Whoever may
# tag a session of the role these are attached to is decided by that role's
# trust policy, so a principal trusted to assume it and not to tag it can read
# and cannot write.
#
# **Nothing here attaches them.** The caller attaches them to the role Splable
# assumes, and withdraws write by detaching them.

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id

  write          = var.write ? 1 : 0
  bucket_write   = var.write && var.bucket_prefix != "" ? 1 : 0
  dns_write      = var.write && length(var.dns_names) > 0 ? 1 : 0
  registry_write = var.registry_write ? 1 : 0

  writing = {
    StringEquals = { "aws:PrincipalTag/splable-access" = "write" }
  }

  # Every role Splable makes lives here, and no other may be changed.
  role_path = "/splable/"
  roles     = "arn:aws:iam::${local.account_id}:role${local.role_path}*"

  # Every parameter Splable writes lives under the same prefix as its roles,
  # in any region.
  parameters = "arn:aws:ssm:*:${local.account_id}:parameter/splable/*"

  # On everything Splable makes that a policy can read a tag of, naming the
  # component it belongs to.
  component_tag = "splable-component"

  route_resources = [
    "arn:aws:elasticloadbalancing:*:${local.account_id}:targetgroup/*/*",
    "arn:aws:elasticloadbalancing:*:${local.account_id}:listener-rule/app/*/*/*/*",
  ]

  # Every queue in the account; the splable-component tag is what narrows it.
  queues = "arn:aws:sqs:*:${local.account_id}:*"

  # Empty makes no bucket statements at all, here or in the boundary.
  buckets        = var.bucket_prefix == "" ? [] : ["arn:aws:s3:::${var.bucket_prefix}-*"]
  bucket_objects = [for b in local.buckets : "${b}/*"]

  caches = [
    "arn:aws:elasticache:*:${local.account_id}:serverlesscache:*",
    "arn:aws:elasticache:*:${local.account_id}:user:*",
    "arn:aws:elasticache:*:${local.account_id}:usergroup:*",
  ]

  security_groups      = "arn:aws:ec2:*:${local.account_id}:security-group/*"
  security_group_rules = "arn:aws:ec2:*:${local.account_id}:security-group-rule/*"
  cache_endpoints      = "arn:aws:ec2:*:${local.account_id}:vpc-endpoint/*"

  repositories = "arn:aws:ecr:*:${local.account_id}:repository/*"

  # A component's buckets, in the boundary: reading and writing objects, never
  # changing a bucket. The role's own policy names which.
  bucket_use = length(local.buckets) == 0 ? [] : [{
    Sid    = "UseSplableBuckets"
    Effect = "Allow"
    Action = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:AbortMultipartUpload",
      "s3:ListMultipartUploadParts",
      "s3:ListBucket",
      "s3:GetBucketLocation",
    ]
    Resource = concat(local.buckets, local.bucket_objects)
  }]

  # A component's caches, in the boundary, which a pod connects to by signing
  # a token with its role: only caches and users Splable made. The role's own
  # policy names which.
  cache_connect = [{
    Sid      = "ConnectToSplableCaches"
    Effect   = "Allow"
    Action   = "elasticache:Connect"
    Resource = slice(local.caches, 0, 2)
    Condition = {
      Null = { "aws:ResourceTag/${local.component_tag}" = "false" }
    }
  }]
}
