# What the module creates, against a mocked provider: no credentials, and
# nothing is made.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{}"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/splable/MyComponent"
    }
  }
}

variables {
  name            = "MyComponent"
  namespace       = "my-namespace"
  service_account = "my-component"
  cluster_name    = "my-cluster"
}

# The two things SplableWrite requires of every role.
run "the_role_has_the_path_and_the_boundary" {
  command = plan

  assert {
    condition     = aws_iam_role.this.path == "/splable/"
    error_message = "Every role should be under /splable/."
  }

  assert {
    condition     = aws_iam_role.this.permissions_boundary == "arn:aws:iam::123456789012:policy/SplableBoundary"
    error_message = "Every role should carry SplableBoundary."
  }
}

run "only_pod_identity_may_assume_it" {
  command = plan

  assert {
    condition = (
      length(data.aws_iam_policy_document.trust.statement) == 1 &&
      one(one(data.aws_iam_policy_document.trust.statement[0].principals).identifiers) == "pods.eks.amazonaws.com"
    )
    error_message = "EKS Pod Identity alone should be trusted."
  }
}

run "it_is_associated_with_one_service_account" {
  command = plan

  assert {
    condition = (
      aws_eks_pod_identity_association.this[0].cluster_name == "my-cluster" &&
      aws_eks_pod_identity_association.this[0].namespace == "my-namespace" &&
      aws_eks_pod_identity_association.this[0].service_account == "my-component"
    )
    error_message = "The association should be for the service account given."
  }
}

run "no_statements_attach_no_policy" {
  command = plan

  assert {
    condition     = length(aws_iam_role_policy.this) == 0
    error_message = "A role with nothing to do should have no policy."
  }
}

run "statements_are_the_policy" {
  command = plan

  variables {
    statements = [{
      sid       = "UseItsQueue"
      actions   = ["sqs:SendMessage"]
      resources = ["arn:aws:sqs:us-east-1:123456789012:my-component-work"]
    }]
  }

  assert {
    condition     = length(aws_iam_role_policy.this) == 1 && length(data.aws_iam_policy_document.this[0].statement) == 1 && one(data.aws_iam_policy_document.this[0].statement[0].actions) == "sqs:SendMessage"
    error_message = "The policy should hold the statements given and no others."
  }
}

run "a_discoverable_role_is_tagged_instead" {
  command = plan

  variables {
    associate       = false
    discoverable_in = ["one", "two"]
  }

  assert {
    condition     = length(aws_eks_pod_identity_association.this) == 0
    error_message = "With associate off, the module should make no association."
  }

  assert {
    condition = aws_iam_role.this.tags == tomap({
      "splable-pod-identity-clusters"        = "one two"
      "splable-pod-identity-namespace"       = "my-namespace"
      "splable-pod-identity-service-account" = "my-component"
    })
    error_message = "The role should be tagged with where to associate it."
  }
}

run "it_is_not_associated_twice" {
  command = plan

  variables {
    discoverable_in = ["one"]
  }

  expect_failures = [var.discoverable_in]
}

run "an_association_needs_a_cluster" {
  command = plan

  variables {
    cluster_name = ""
  }

  expect_failures = [var.cluster_name]
}

run "tags_are_added_to_the_modules_own" {
  command = plan

  variables {
    tags = { "cost-centre" = "1234" }
  }

  assert {
    condition     = aws_iam_role.this.tags["cost-centre"] == "1234" && aws_eks_pod_identity_association.this[0].tags["cost-centre"] == "1234"
    error_message = "The tags given should be added, and the module's own kept."
  }
}

run "a_tag_of_splables_is_refused" {
  command = plan

  variables {
    tags = { "splable-component" = "another" }
  }

  expect_failures = [var.tags]
}
