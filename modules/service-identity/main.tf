# The AWS identity a component's pods run as.
#
# **The path and the boundary are not inputs.** SplableWrite, the policy that
# says what Splable may change in an account, lets it create a role only under
# /splable/ and only carrying the SplableBoundary permissions boundary. A role
# made any other way would be refused at apply, after a plan that looked fine.
# Fixing both here means no caller can get them wrong, and every role Splable
# made is in one place.
#
# **The role, its policy and its association come from one call.** The
# namespace and service account the association names are the ones Splable
# writes into the component's manifests, so the two cannot drift apart.
#
# **Or the association is made with the cluster.** Destroying a cluster takes
# its associations with it, and a pod gets credentials only when it is
# created. So where a cluster is destroyed and made again, on a schedule for
# example, its associations have to be back before its pods start. With
# discoverable_in the role is tagged instead, for whatever creates the cluster
# to find and associate.

locals {
  path = "/splable/"

  # What to read to associate the role in its cluster. Cluster names
  # are separated by spaces, which a tag value may hold and a name may not.
  discovery_tags = length(var.discoverable_in) == 0 ? {} : {
    "splable-pod-identity-clusters"        = join(" ", var.discoverable_in)
    "splable-pod-identity-namespace"       = var.namespace
    "splable-pod-identity-service-account" = var.service_account
  }

  boundary_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/SplableBoundary"
}

data "aws_caller_identity" "current" {}

# EKS Pod Identity rather than IAM roles for service accounts. sts:TagSession
# as well as AssumeRole, because Pod Identity tags the session it takes and a
# trust policy allowing only AssumeRole refuses it - the failure being a pod
# with no credentials.
data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  name                 = var.name
  path                 = local.path
  permissions_boundary = local.boundary_arn
  description          = var.description != "" ? var.description : "The pods of ${var.namespace}/${var.service_account}, made by Splable."
  assume_role_policy   = data.aws_iam_policy_document.trust.json
  tags                 = merge(var.tags, local.discovery_tags)
}

data "aws_iam_policy_document" "this" {
  count = length(var.statements) > 0 ? 1 : 0

  dynamic "statement" {
    for_each = var.statements
    content {
      sid       = statement.value.sid
      actions   = statement.value.actions
      resources = statement.value.resources

      dynamic "condition" {
        for_each = statement.value.conditions
        content {
          test     = condition.value.test
          variable = condition.value.variable
          values   = condition.value.values
        }
      }
    }
  }
}

# Inline rather than a managed policy: it belongs to this role alone, and goes
# with it. SplableWrite holds PutRolePolicy to the same boundary condition as
# CreateRole, so it cannot be used to widen the role later.
resource "aws_iam_role_policy" "this" {
  count = length(var.statements) > 0 ? 1 : 0

  name   = var.name
  role   = aws_iam_role.this.name
  policy = data.aws_iam_policy_document.this[0].json
}

resource "aws_eks_pod_identity_association" "this" {
  count = var.associate ? 1 : 0

  cluster_name         = var.cluster_name
  namespace            = var.namespace
  service_account      = var.service_account
  role_arn             = aws_iam_role.this.arn
  disable_session_tags = var.disable_session_tags
  tags                 = var.tags
}
