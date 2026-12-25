# What Splable may change in an account that holds images: the ECR repositories
# your components declare, made with ecr-repository.
#
# **Apart from SplableWrite**, so an account that holds images and runs nothing
# grants this alone: no roles, associations or parameters.
#
# **Scoped by tag.** A repository is created only carrying splable-component,
# and changed or deleted only where it does. ECR cannot tell tagging a new
# repository from tagging an old one: README.md says what follows.
resource "aws_iam_policy" "registry_write" {
  count = local.registry_write

  name        = "SplableRegistryWrite"
  description = "What Splable may change in this registry account: ECR repositories tagged splable-component, made from its components' intents. Attached only where the tenant allows it."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "CreateTaggedRepositories"
        Effect   = "Allow"
        Action   = ["ecr:CreateRepository", "ecr:TagResource"]
        Resource = local.repositories
        Condition = merge(local.writing, {
          Null = { "aws:RequestTag/${local.component_tag}" = "false" }
        })
      },
      {
        Sid    = "LookAfterItsOwnRepositories"
        Effect = "Allow"
        Action = [
          "ecr:DeleteRepository",
          "ecr:PutImageTagMutability",
          "ecr:PutLifecyclePolicy",
          "ecr:GetLifecyclePolicy",
          "ecr:DeleteLifecyclePolicy",
          "ecr:SetRepositoryPolicy",
          "ecr:GetRepositoryPolicy",
          "ecr:DeleteRepositoryPolicy",
          "ecr:ListTagsForResource",
          "ecr:TagResource",
          "ecr:UntagResource",
        ]
        Resource = local.repositories
        Condition = merge(local.writing, {
          Null = { "aws:ResourceTag/${local.component_tag}" = "false" }
        })
      },
      # The provider's read-back. Names and settings, never images.
      {
        Sid       = "DescribeRepositories"
        Effect    = "Allow"
        Action    = "ecr:DescribeRepositories"
        Resource  = "*"
        Condition = local.writing
      },
    ]
  })
}
