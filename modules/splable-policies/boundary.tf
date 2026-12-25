# The ceiling for every role Splable makes: everything a component's pods may
# ever be allowed to do, whatever the role's own policy says. Splable cannot
# make a role without it, or widen one past it.
#
# Nothing in it writes IAM or assumes another role, so a role made under it
# cannot widen itself or step sideways. The reads of parameters, secrets and
# databases are not narrowed to Splable's own, because components read ones it
# did not make: each role's own policy is what names them.
resource "aws_iam_policy" "boundary" {
  count = local.write

  name        = "SplableBoundary"
  description = "Permissions boundary every role Splable creates must carry: the most any component's role may be granted."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat([
      {
        Sid    = "ReadParametersAndSecrets"
        Effect = "Allow"
        Action = [
          "ssm:GetParameter",
          "ssm:GetParameters",
          "ssm:GetParametersByPath",
          "secretsmanager:GetSecretValue",
          "kms:Decrypt",
        ]
        Resource = "*"
      },
      {
        Sid    = "ConnectToDatabases"
        Effect = "Allow"
        Action = [
          "rds-db:connect",
          "rds:DescribeDBClusters",
        ]
        Resource = "*"
      },
      {
        Sid    = "PullImagesAndFindClusters"
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
          "eks:DescribeCluster",
        ]
        Resource = "*"
      },
      # A component's queues: sending, receiving and settling
      # messages, never changing a queue. Only queues Splable made, which
      # carry splable-component; the role's own policy names which.
      {
        Sid    = "UseSplableQueues"
        Effect = "Allow"
        Action = [
          "sqs:SendMessage",
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:ChangeMessageVisibility",
          "sqs:GetQueueAttributes",
        ]
        Resource = local.queues
        Condition = {
          Null = { "aws:ResourceTag/${local.component_tag}" = "false" }
        }
      },
    ], local.bucket_use, local.cache_connect)
  })
}
