# What Splable may change about ElastiCache caches: the ones your components
# declare, made with elasticache-component-cache - a serverless cache, the user
# and user group it is reached as, and a security group.
#
# **Beside SplableWrite rather than in it**, because a managed policy holds
# 6,144 characters and SplableWrite is close to it.
#
# **Scoped by tag.** Each is created only carrying splable-component, and
# changed only where it does. EC2 lets a security group be tagged only as it is
# made, so another one cannot be brought within reach. ElastiCache cannot tell
# tagging a new cache from tagging an old one: README.md says what follows.
#
# **ElastiCache makes a serverless cache's VPC endpoint with the caller's
# credentials**, so this policy grants it - only for an endpoint tagged
# AmazonElastiCacheManaged, which ElastiCache tags it with, and only through a
# service. The account's ElastiCache service-linked role is made the first time
# a cache is.
#
# **A cache whose creation failed is out of reach.** ElastiCache reads no tags
# of a cache in create-failed, so the tag conditions refuse deleting it, and
# the next apply fails on its name. It has to be deleted by hand.
resource "aws_iam_policy" "cache_write" {
  count = local.write

  name        = "SplableCacheWrite"
  description = "What Splable may change about ElastiCache caches and their security groups carrying splable-component, made from its components' intents. Attached only where the tenant allows Splable to write."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "CreateTaggedCaches"
        Effect = "Allow"
        Action = [
          "elasticache:CreateServerlessCache",
          "elasticache:CreateUser",
          "elasticache:CreateUserGroup",
          "elasticache:AddTagsToResource",
        ]
        Resource = local.caches
        Condition = merge(local.writing, {
          Null = { "aws:RequestTag/${local.component_tag}" = "false" }
        })
      },
      {
        Sid    = "LookAfterItsOwnCaches"
        Effect = "Allow"
        Action = [
          # Also authorised on the user a group is made with, and the group a
          # cache is made with, which carry the tag already.
          "elasticache:CreateUserGroup",
          "elasticache:CreateServerlessCache",
          "elasticache:ModifyServerlessCache",
          "elasticache:DeleteServerlessCache",
          "elasticache:ModifyUser",
          "elasticache:DeleteUser",
          "elasticache:ModifyUserGroup",
          "elasticache:DeleteUserGroup",
          "elasticache:AddTagsToResource",
          "elasticache:RemoveTagsFromResource",
        ]
        Resource = local.caches
        Condition = merge(local.writing, {
          Null = { "aws:ResourceTag/${local.component_tag}" = "false" }
        })
      },
      # The first cache in an account makes ElastiCache's service-linked
      # role, which only ElastiCache can assume.
      {
        Sid      = "LetElastiCacheMakeItsEndpoints"
        Effect   = "Allow"
        Action   = "iam:CreateServiceLinkedRole"
        Resource = "arn:aws:iam::${local.account_id}:role/aws-service-role/elasticache.amazonaws.com/AWSServiceRoleForElastiCache*"
        Condition = {
          StringEquals = merge(local.writing.StringEquals, {
            "iam:AWSServiceName" = "elasticache.amazonaws.com"
          })
        }
      },
      # A security group, created in any VPC only carrying splable-component.
      # The tag is authorised as CreateTags at creation, and a rule's tags
      # as the rule is made.
      {
        Sid      = "CreateTaggedSecurityGroups"
        Effect   = "Allow"
        Action   = "ec2:CreateSecurityGroup"
        Resource = local.security_groups
        Condition = merge(local.writing, {
          Null = { "aws:RequestTag/${local.component_tag}" = "false" }
        })
      },
      # The VPC a group is made in is authorised too, and carries no tag of
      # the request's.
      {
        Sid       = "InAnyVpc"
        Effect    = "Allow"
        Action    = "ec2:CreateSecurityGroup"
        Resource  = "arn:aws:ec2:*:${local.account_id}:vpc/*"
        Condition = local.writing
      },
      {
        Sid      = "TagSecurityGroupsAsTheyAreMade"
        Effect   = "Allow"
        Action   = "ec2:CreateTags"
        Resource = [local.security_groups, local.security_group_rules]
        Condition = {
          StringEquals = merge(local.writing.StringEquals, {
            "ec2:CreateAction" = ["CreateSecurityGroup", "AuthorizeSecurityGroupIngress"]
          })
        }
      },
      {
        Sid    = "LookAfterItsOwnSecurityGroups"
        Effect = "Allow"
        Action = [
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:ModifySecurityGroupRules",
          "ec2:UpdateSecurityGroupRuleDescriptionsIngress",
          "ec2:DeleteSecurityGroup",
          "ec2:CreateTags",
          "ec2:DeleteTags",
        ]
        Resource = local.security_groups
        Condition = merge(local.writing, {
          Null = { "aws:ResourceTag/${local.component_tag}" = "false" }
        })
      },
      # The rules themselves carry no tag IAM reads until they exist; which
      # group they belong to is held by the statement above.
      {
        Sid    = "WriteItsOwnSecurityGroupRules"
        Effect = "Allow"
        Action = [
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:ModifySecurityGroupRules",
        ]
        Resource  = local.security_group_rules
        Condition = local.writing
      },
      # The cache's endpoint, which ElastiCache makes, tags and removes
      # with this role's credentials.
      {
        Sid      = "ElastiCacheMakesItsEndpoints"
        Effect   = "Allow"
        Action   = "ec2:CreateVpcEndpoint"
        Resource = local.cache_endpoints
        Condition = {
          StringEquals = merge(local.writing.StringEquals, {
            "aws:RequestTag/AmazonElastiCacheManaged" = "true"
          })
        }
      },
      {
        Sid    = "InTheCachesSubnets"
        Effect = "Allow"
        Action = "ec2:CreateVpcEndpoint"
        Resource = [
          "arn:aws:ec2:*:${local.account_id}:vpc/*",
          "arn:aws:ec2:*:${local.account_id}:subnet/*",
          local.security_groups,
        ]
        Condition = merge(local.writing, {
          Bool = { "aws:ViaAWSService" = "true" }
        })
      },
      {
        Sid      = "TaggedAsItMakesThem"
        Effect   = "Allow"
        Action   = "ec2:CreateTags"
        Resource = local.cache_endpoints
        Condition = {
          StringEquals = merge(local.writing.StringEquals, {
            "ec2:CreateAction" = "CreateVpcEndpoint"
          })
        }
      },
      {
        Sid      = "AndRemovesThem"
        Effect   = "Allow"
        Action   = ["ec2:DeleteVpcEndpoints", "ec2:ModifyVpcEndpoint"]
        Resource = local.cache_endpoints
        Condition = {
          StringEquals = merge(local.writing.StringEquals, {
            "aws:ResourceTag/AmazonElastiCacheManaged" = "true"
          })
        }
      },
      # What the provider and ElastiCache read: the subnets a cache goes in,
      # their ranges, and what was made. Metadata only, across the account.
      {
        Sid    = "FindWhereCachesGo"
        Effect = "Allow"
        Action = [
          "ec2:DescribeVpcs",
          "ec2:DescribeVpcAttribute",
          "ec2:DescribeSubnets",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeSecurityGroupRules",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DescribeVpcEndpoints",
          "elasticache:DescribeServerlessCaches",
          "elasticache:DescribeUsers",
          "elasticache:DescribeUserGroups",
          "elasticache:ListTagsForResource",
        ]
        Resource  = "*"
        Condition = local.writing
      },
    ]
  })
}
