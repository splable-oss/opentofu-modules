# What the module creates, planned against a mocked provider: no credentials,
# and nothing is made.

mock_provider "aws" {}

variables {
  component = "my-component"
  name      = "log-level"
  path      = "/splable/my-component/log-level"
}

run "a_value_makes_a_string" {
  command = plan

  variables {
    value = "debug"
  }

  assert {
    condition     = length(aws_ssm_parameter.this) == 1 && length(aws_ssm_parameter.secure) == 0
    error_message = "A value should make the String and nothing else."
  }

  assert {
    condition     = aws_ssm_parameter.this[0].type == "String" && nonsensitive(aws_ssm_parameter.this[0].value) == "debug"
    error_message = "The String should hold the value given."
  }

  assert {
    condition     = aws_ssm_parameter.this[0].name == var.path
    error_message = "The parameter should be at the path given."
  }

  assert {
    condition     = output.secure == false
    error_message = "A String should not be reported as secure."
  }
}

run "no_value_makes_a_secure_string" {
  command = plan

  assert {
    condition     = length(aws_ssm_parameter.secure) == 1 && length(aws_ssm_parameter.this) == 0
    error_message = "No value should make the SecureString and nothing else."
  }

  assert {
    condition     = aws_ssm_parameter.secure[0].type == "SecureString" && aws_ssm_parameter.secure[0].name == var.path
    error_message = "The SecureString should be at the path given."
  }

  # Raising the version is what would write the placeholder again, over the
  # value its owner set.
  assert {
    condition     = aws_ssm_parameter.secure[0].value_wo_version == 1
    error_message = "The placeholder's version must never move."
  }

  assert {
    condition     = output.secure == true
    error_message = "A SecureString should be reported as secure."
  }
}

run "the_description_names_the_component" {
  command = plan

  assert {
    condition     = strcontains(aws_ssm_parameter.secure[0].description, "my-component's log-level")
    error_message = "An empty description should name the component and the value."
  }
}

run "a_description_given_is_used" {
  command = plan

  variables {
    description = "How much the component logs."
  }

  assert {
    condition     = aws_ssm_parameter.secure[0].description == "How much the component logs."
    error_message = "A description given should be used as it is."
  }
}

# SplableWrite allows writes under /splable/ alone, so any other path has to be
# refused before an apply.
run "a_path_outside_splable_is_refused" {
  command = plan

  variables {
    path = "/my-component/log-level"
  }

  expect_failures = [var.path]
}

run "a_path_that_only_starts_like_splable_is_refused" {
  command = plan

  variables {
    path = "/splable-other/log-level"
  }

  expect_failures = [var.path]
}

run "the_prefix_alone_is_refused" {
  command = plan

  variables {
    path = "/splable/"
  }

  expect_failures = [var.path]
}

run "tags_are_added_to_the_modules_own" {
  command = plan

  variables {
    tags = { "cost-centre" = "1234" }
  }

  assert {
    condition     = aws_ssm_parameter.secure[0].tags["cost-centre"] == "1234"
    error_message = "The tags given should be added, and the module's own kept."
  }
}

run "a_string_is_tagged_too" {
  command = plan

  variables {
    tags  = { "cost-centre" = "1234" }
    value = "debug"
  }

  assert {
    condition     = aws_ssm_parameter.this[0].tags["cost-centre"] == "1234"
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
