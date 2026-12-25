# What Splable may change where your components run: the roles and Pod Identity
# associations their pods use, the parameters they read, and their routes and
# queues.
#
# **What it may make is capped twice.** A role is created only under /splable/,
# and only carrying SplableBoundary, so nothing Splable makes can be granted
# more than the boundary allows - including by a later PutRolePolicy, which is
# held to the same condition. Roles outside the path cannot be changed.
#
# What the cap does not cover: who a created role trusts. IAM has no condition
# on a trust policy's contents, so a role under the path could be made
# assumable from elsewhere, or by Splable itself. The boundary is what limits
# the damage.
#
# Nor are associations scoped to the ones Splable made. README.md says what
# these policies do not prevent.
resource "aws_iam_policy" "write" {
  count = local.write

  name        = "SplableWrite"
  description = "What Splable may change in this account: roles under ${local.role_path} carrying SplableBoundary, and their Pod Identity associations. Attached only where the tenant allows Splable to write."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Create, and grant, only with the boundary on. The condition is checked
      # on every call that changes what a role may do, not only on creation.
      {
        Sid    = "GrantOnlyWithinTheBoundary"
        Effect = "Allow"
        Action = [
          "iam:CreateRole",
          "iam:PutRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
          "iam:PutRolePermissionsBoundary",
        ]
        Resource = local.roles
        Condition = {
          StringEquals = merge(local.writing.StringEquals, {
            "iam:PermissionsBoundary" = aws_iam_policy.boundary[0].arn
          })
        }
      },
      # Everything else a reconciler does to a role it owns: read it back,
      # tag it, change its trust and description, delete it.
      {
        Sid    = "LookAfterItsOwnRoles"
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies",
          "iam:ListInstanceProfilesForRole",
          "iam:ListRoleTags",
          "iam:TagRole",
          "iam:UntagRole",
          "iam:UpdateRole",
          "iam:UpdateRoleDescription",
          "iam:UpdateAssumeRolePolicy",
          "iam:DeleteRole",
        ]
        Resource  = local.roles
        Condition = local.writing
      },
      # Looking a role up by name before creating it, which a reconciler does
      # whenever it knows the name it wants. A role that does not exist has no
      # path for IAM to match against the statement above, so asking for one is
      # refused rather than answered NoSuchEntity - and a refusal never becomes
      # a create. Read-only, but it reaches every role in the account.
      {
        Sid       = "FindRolesBeforeMakingThem"
        Effect    = "Allow"
        Action    = "iam:GetRole"
        Resource  = "arn:aws:iam::${local.account_id}:role/*"
        Condition = local.writing
      },
      # Creating an association passes the role to EKS Pod Identity, and only
      # roles under the path can be passed - so no association can hand a pod
      # a role Splable did not make.
      {
        Sid      = "PassItsOwnRolesToPods"
        Effect   = "Allow"
        Action   = "iam:PassRole"
        Resource = local.roles
        Condition = {
          StringEquals = merge(local.writing.StringEquals, {
            "iam:PassedToService" = "pods.eks.amazonaws.com"
          })
        }
      },
      {
        Sid    = "AssociateThemWithServiceAccounts"
        Effect = "Allow"
        Action = [
          "eks:CreatePodIdentityAssociation",
          "eks:UpdatePodIdentityAssociation",
          "eks:DeletePodIdentityAssociation",
          "eks:DescribePodIdentityAssociation",
          "eks:ListPodIdentityAssociations",
          "eks:TagResource",
          "eks:UntagResource",
        ]
        Resource = [
          "arn:aws:eks:*:${local.account_id}:cluster/*",
          "arn:aws:eks:*:${local.account_id}:podidentityassociation/*/*",
        ]
        Condition = local.writing
      },
      # A component's parameters, made with ssm-parameter, under /splable/,
      # written and read back by the reconciler. Read here as
      # well as written because the provider reads each one back after
      # writing it, and SplableIntegration's own reads do not reach SSM.
      {
        Sid    = "WriteItsOwnParameters"
        Effect = "Allow"
        Action = [
          "ssm:PutParameter",
          "ssm:DeleteParameter",
          "ssm:GetParameter",
          "ssm:GetParameters",
          "ssm:AddTagsToResource",
          "ssm:RemoveTagsFromResource",
          "ssm:ListTagsForResource",
        ]
        Resource  = local.parameters
        Condition = local.writing
      },
      # A component's route: a target group and a listener rule, created
      # only carrying splable-component - so your own target groups and
      # rules, which do not, are out of reach of every statement after this.
      # CreateRule is authorised on the listener as well as the rule, so any
      # listener may take one; Splable chooses which, and at what priority,
      # from the component's settings.
      {
        Sid    = "CreateTaggedRoutes"
        Effect = "Allow"
        Action = [
          "elasticloadbalancing:CreateTargetGroup",
          "elasticloadbalancing:CreateRule",
        ]
        Resource = concat(local.route_resources, [
          "arn:aws:elasticloadbalancing:*:${local.account_id}:listener/app/*/*/*",
        ])
        Condition = merge(local.writing, {
          Null = { "aws:RequestTag/${local.component_tag}" = "false" }
        })
      },
      # Tagging is a call of its own, even at creation.
      {
        Sid      = "TagRoutesAsTheyAreMade"
        Effect   = "Allow"
        Action   = "elasticloadbalancing:AddTags"
        Resource = local.route_resources
        Condition = merge(local.writing, {
          StringEquals = merge(local.writing.StringEquals, {
            "elasticloadbalancing:CreateAction" = ["CreateTargetGroup", "CreateRule"]
          })
        })
      },
      {
        Sid    = "LookAfterItsOwnRoutes"
        Effect = "Allow"
        Action = [
          "elasticloadbalancing:ModifyTargetGroup",
          "elasticloadbalancing:ModifyTargetGroupAttributes",
          "elasticloadbalancing:DeleteTargetGroup",
          "elasticloadbalancing:ModifyRule",
          "elasticloadbalancing:SetRulePriorities",
          "elasticloadbalancing:DeleteRule",
          "elasticloadbalancing:AddTags",
          "elasticloadbalancing:RemoveTags",
        ]
        Resource = local.route_resources
        Condition = merge(local.writing, {
          Null = { "aws:ResourceTag/${local.component_tag}" = "false" }
        })
      },
      # A component's queue and its dead-letter queue, created only carrying
      # splable-component, as routes are. A tag given at creation is
      # authorised as TagQueue as well, and SQS cannot tell that from tagging
      # a queue that exists: README.md says what follows.
      {
        Sid    = "CreateTaggedQueues"
        Effect = "Allow"
        Action = [
          "sqs:CreateQueue",
          "sqs:TagQueue",
        ]
        Resource = local.queues
        Condition = merge(local.writing, {
          Null = { "aws:RequestTag/${local.component_tag}" = "false" }
        })
      },
      # Reading a queue back is not held to its tag: the provider reads one
      # the moment it is made, before its tag is visible to IAM, and is
      # refused. Attributes and tags only, never messages.
      {
        Sid    = "ReadQueues"
        Effect = "Allow"
        Action = [
          "sqs:GetQueueAttributes",
          "sqs:GetQueueUrl",
          "sqs:ListQueueTags",
        ]
        Resource  = local.queues
        Condition = local.writing
      },
      {
        Sid    = "LookAfterItsOwnQueues"
        Effect = "Allow"
        Action = [
          "sqs:SetQueueAttributes",
          "sqs:TagQueue",
          "sqs:UntagQueue",
          "sqs:DeleteQueue",
        ]
        Resource = local.queues
        Condition = merge(local.writing, {
          Null = { "aws:ResourceTag/${local.component_tag}" = "false" }
        })
      },
      # What the provider reads to find the VPC, load balancer, listener and
      # zone those modules name, and to read back what it made. Metadata
      # only, across the account. The aws_vpc and aws_lb data sources read
      # attributes as well as the resource, so both are here.
      {
        Sid    = "FindWhereRoutesGo"
        Effect = "Allow"
        Action = [
          "ec2:DescribeVpcs",
          "ec2:DescribeVpcAttribute",
          "elasticloadbalancing:DescribeLoadBalancers",
          "elasticloadbalancing:DescribeLoadBalancerAttributes",
          "elasticloadbalancing:DescribeListeners",
          "elasticloadbalancing:DescribeListenerAttributes",
          "elasticloadbalancing:DescribeRules",
          "elasticloadbalancing:DescribeTargetGroups",
          "elasticloadbalancing:DescribeTargetGroupAttributes",
          "elasticloadbalancing:DescribeTags",
          "route53:ListHostedZones",
          "route53:ListHostedZonesByName",
          "route53:GetHostedZone",
          "route53:ListResourceRecordSets",
          "route53:ListTagsForResource",
          "route53:GetChange",
        ]
        Resource  = "*"
        Condition = local.writing
      },
      # The header a load balancer behind CloudFront can require of every rule
      # on it, which lb-listener-rule reads when the load balancer's
      # splable:origin-header-parameter tag names the parameter. Only under
      # this path, and only read.
      {
        Sid       = "ReadTheOriginHeader"
        Effect    = "Allow"
        Action    = "ssm:GetParameter"
        Resource  = "arn:aws:ssm:*:${local.account_id}:parameter/cloudfront-origin/*/header"
        Condition = local.writing
      },
      # The provider's read of a parameter's metadata, which takes no resource:
      # names and descriptions across the account, never values.
      {
        Sid       = "DescribeParameters"
        Effect    = "Allow"
        Action    = "ssm:DescribeParameters"
        Resource  = "*"
        Condition = local.writing
      },
    ]
  })
}
