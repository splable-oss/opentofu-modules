# What the module creates, against a mocked provider: no credentials, and
# nothing is made. Applied rather than planned, since SplableWrite names the
# boundary's ARN, which is known once the boundary is made.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::123456789012:policy/Mocked"
    }
  }
}

variables {
  write          = true
  registry_write = true
  bucket_prefix  = "my-company"
  dns_names      = ["*.apps.example.com"]
}

run "nothing_is_granted_by_default" {
  variables {
    write          = false
    registry_write = false
    bucket_prefix  = ""
    dns_names      = []
  }

  assert {
    condition     = length(output.policy_arns) == 0 && output.boundary_arn == null
    error_message = "With nothing opted into, no policy should be made."
  }
}

run "buckets_and_names_need_write" {
  variables {
    write          = false
    registry_write = false
  }

  assert {
    condition     = length(output.policy_arns) == 0
    error_message = "A prefix or a name alone should grant nothing."
  }
}

run "images_alone_grant_repositories_alone" {
  variables {
    write         = false
    bucket_prefix = ""
    dns_names     = []
  }

  assert {
    condition     = keys(output.policy_arns) == ["SplableRegistryWrite"] && output.boundary_arn == null
    error_message = "An account that holds images should grant SplableRegistryWrite and nothing else."
  }
}

run "no_prefix_grants_no_buckets" {
  variables {
    bucket_prefix = ""
  }

  assert {
    condition     = length(aws_iam_policy.bucket_write) == 0 && !strcontains(aws_iam_policy.boundary[0].policy, "s3:")
    error_message = "With no prefix, neither the policies nor the boundary should mention a bucket."
  }
}

# Each is named for the policy it is, and the boundary is not among them: on
# Splable's own role it would grant what it is there to limit.
run "every_policy_but_the_boundary_is_to_be_attached" {
  assert {
    condition     = keys(output.policy_arns) == ["SplableBucketWrite", "SplableCacheWrite", "SplableDnsWrite", "SplableRegistryWrite", "SplableWrite"]
    error_message = "Every policy should be given to attach, by its name, and SplableBoundary should not."
  }
}

# IAM's limit, which it counts without white space. The policies are written
# without any.
run "each_policy_fits" {
  assert {
    condition = alltrue([
      for p in concat(aws_iam_policy.boundary, aws_iam_policy.write, aws_iam_policy.bucket_write, aws_iam_policy.cache_write, aws_iam_policy.dns_write, aws_iam_policy.registry_write) :
      length(p.policy) <= 6144
    ])
    error_message = "A managed policy holds 6,144 characters."
  }
}

# Splable takes a session tagged for writing only when it writes, and anybody
# else trusted to assume the role cannot tag theirs.
run "every_statement_needs_a_session_tagged_for_writing" {
  assert {
    condition = [
      for s in flatten([
        for p in concat(aws_iam_policy.write, aws_iam_policy.bucket_write, aws_iam_policy.cache_write, aws_iam_policy.dns_write, aws_iam_policy.registry_write) :
        jsondecode(p.policy).Statement
      ]) : s.Sid if try(s.Condition.StringEquals["aws:PrincipalTag/splable-access"], "") != "write"
    ] == ["ReadTheAccountsAlias"]
    error_message = "Only the read of the account's alias, which a plan makes too, should work without the tag."
  }
}

run "a_role_is_made_only_within_the_boundary" {
  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_policy.write[0].policy).Statement :
      s.Resource == "arn:aws:iam::123456789012:role/splable/*" && s.Condition.StringEquals["iam:PermissionsBoundary"] == output.boundary_arn
      if length(setintersection(flatten([s.Action]), ["iam:CreateRole", "iam:PutRolePolicy", "iam:AttachRolePolicy", "iam:PutRolePermissionsBoundary"])) > 0
    ])
    error_message = "What a role may do should be changed only under /splable/, and only with SplableBoundary on it."
  }

  assert {
    condition     = !strcontains(aws_iam_policy.write[0].policy, "DeleteRolePermissionsBoundary")
    error_message = "Splable should not be able to take the boundary off a role."
  }
}

run "the_boundary_cannot_be_used_to_widen_a_role" {
  assert {
    condition = length([
      for a in flatten([for s in jsondecode(aws_iam_policy.boundary[0].policy).Statement : s.Action]) :
      a if startswith(a, "iam:") || startswith(a, "sts:") || strcontains(a, "*")
    ]) == 0
    error_message = "Nothing in the boundary should reach IAM or another role, or be a wildcard."
  }
}

run "buckets_are_held_to_the_prefix" {
  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_policy.bucket_write[0].policy).Statement :
      alltrue([for r in flatten([s.Resource]) : startswith(r, "arn:aws:s3:::my-company-")]) if s.Sid != "ReadTheAccountsAlias"
    ])
    error_message = "Every bucket statement should be held to the prefix."
  }
}

run "dns_is_held_to_the_names_and_to_a_records" {
  assert {
    condition = (
      length(jsondecode(aws_iam_policy.dns_write[0].policy).Statement) == 1 &&
      jsondecode(aws_iam_policy.dns_write[0].policy).Statement[0].Condition["ForAllValues:StringLike"]["route53:ChangeResourceRecordSetsNormalizedRecordNames"] == ["*.apps.example.com"] &&
      jsondecode(aws_iam_policy.dns_write[0].policy).Statement[0].Condition["ForAllValues:StringEquals"]["route53:ChangeResourceRecordSetsRecordTypes"] == ["A"] &&
      length(jsondecode(aws_iam_policy.dns_write[0].policy).Statement[0].Condition.Null) == 2
    )
    error_message = "Only A records under the names given should be changed, and a request naming neither should be refused."
  }
}

run "a_long_prefix_is_refused" {
  command = plan

  variables {
    bucket_prefix = "a-prefix-longer-than-twenty"
  }

  expect_failures = [var.bucket_prefix]
}

run "every_name_at_once_is_refused" {
  command = plan

  variables {
    dns_names = ["*"]
  }

  expect_failures = [var.dns_names]
}
