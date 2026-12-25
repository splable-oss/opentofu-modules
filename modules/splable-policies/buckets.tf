# What Splable may change about S3 buckets: the ones your components declare,
# made with s3-component-bucket and named under bucket_prefix.
#
# **Beside SplableWrite rather than in it**, because a managed policy holds
# 6,144 characters and SplableWrite is close to it.
#
# **Scoped by name, not by tag.** A bucket is created only carrying
# splable-component, which S3 checks at creation. After that S3 reads a
# bucket's tags in a policy only once attribute-based access control is on, and
# turning it on is itself a call a tag cannot scope - so the prefix is what
# keeps other buckets out of reach. The reads are of a bucket's settings, never
# its objects, and of the account's alias.
resource "aws_iam_policy" "bucket_write" {
  count = local.bucket_write

  name        = "SplableBucketWrite"
  description = "What Splable may change about S3 buckets named under the tenant's bucket prefix, made from its components' intents. Attached only where the tenant allows Splable to write."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # A bucket's name ends with the account's alias, which
      # s3-component-bucket reads where it is applied. Read-only, and
      # read in a plan too, so not only for a session tagged for writing.
      {
        Sid      = "ReadTheAccountsAlias"
        Effect   = "Allow"
        Action   = "iam:ListAccountAliases"
        Resource = "*"
      },
      {
        Sid    = "CreateTaggedBuckets"
        Effect = "Allow"
        Action = [
          "s3:CreateBucket",
          "s3:TagResource",
          "s3:PutBucketTagging",
        ]
        Resource = local.buckets
        Condition = merge(local.writing, {
          Null = { "aws:RequestTag/${local.component_tag}" = "false" }
        })
      },
      {
        Sid    = "LookAfterItsOwnBuckets"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation",
          "s3:GetBucketAcl",
          "s3:GetBucketCORS",
          "s3:GetBucketWebsite",
          "s3:GetBucketVersioning",
          "s3:GetAccelerateConfiguration",
          "s3:GetBucketRequestPayment",
          "s3:GetBucketLogging",
          "s3:GetLifecycleConfiguration",
          "s3:GetReplicationConfiguration",
          "s3:GetEncryptionConfiguration",
          "s3:GetBucketObjectLockConfiguration",
          "s3:GetBucketPolicy",
          "s3:GetBucketTagging",
          "s3:GetBucketPublicAccessBlock",
          "s3:GetBucketOwnershipControls",
          "s3:PutBucketPublicAccessBlock",
          "s3:PutBucketPolicy",
          "s3:DeleteBucketPolicy",
          "s3:PutBucketVersioning",
          "s3:PutLifecycleConfiguration",
          # A component's tags change after its bucket is made, and S3 does
          # not match PutBucketTagging to CreateTaggedBuckets' condition.
          "s3:PutBucketTagging",
          "s3:TagResource",
          "s3:UntagResource",
          "s3:DeleteBucket",
        ]
        Resource  = local.buckets
        Condition = local.writing
      },
      # Emptying a bucket, which removing one does only when its intent says
      # its objects may go (force_destroy).
      {
        Sid    = "EmptyItsOwnBucketsWhenTold"
        Effect = "Allow"
        Action = [
          "s3:ListBucketVersions",
          "s3:DeleteObject",
          "s3:DeleteObjectVersion",
        ]
        Resource  = concat(local.buckets, local.bucket_objects)
        Condition = local.writing
      },
    ]
  })
}
