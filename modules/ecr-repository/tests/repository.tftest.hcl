# What the module creates, against a mocked provider: no credentials, and
# nothing is made.

mock_provider "aws" {}

variables {
  name = "my-component"
}

run "tags_are_fixed_except_main" {
  command = plan

  assert {
    condition     = aws_ecr_repository.this.name == "my-component" && aws_ecr_repository.this.image_tag_mutability == "IMMUTABLE_WITH_EXCLUSION"
    error_message = "Tags should be fixed unless they are excluded."
  }

  assert {
    condition     = [for f in aws_ecr_repository.this.image_tag_mutability_exclusion_filter : f.filter] == ["main"]
    error_message = "main should be the one tag that moves."
  }
}

run "no_mutable_tags_fixes_every_tag" {
  command = plan

  variables {
    mutable_tags = []
  }

  assert {
    condition     = aws_ecr_repository.this.image_tag_mutability == "IMMUTABLE"
    error_message = "With no mutable tags, every tag should be fixed."
  }
}

run "untagged_images_expire" {
  command = plan

  assert {
    condition     = [for r in jsondecode(aws_ecr_lifecycle_policy.this.policy).rules : [r.selection.tagStatus, r.selection.countNumber]] == [["untagged", 14]]
    error_message = "Only untagged images should expire, after 14 days."
  }
}

run "a_preview_repository_is_apart_and_expires" {
  command = plan

  variables {
    preview = true
  }

  assert {
    condition     = aws_ecr_repository.this.name == "preview/my-component"
    error_message = "A preview repository should be under the prefix."
  }

  # "any" matches everything, so a rule after it would never be reached.
  assert {
    condition     = [for r in jsondecode(aws_ecr_lifecycle_policy.this.policy).rules : r.selection.tagStatus] == ["untagged", "any"]
    error_message = "Every preview image should expire, by the last rule."
  }
}

run "images_are_not_deleted_with_it" {
  command = plan

  assert {
    condition     = aws_ecr_repository.this.force_delete == false
    error_message = "Removing a repository that holds images should fail by default."
  }
}

run "tags_given_are_set" {
  command = plan

  variables {
    tags = { "splable-component" = "my-component" }
  }

  assert {
    condition     = aws_ecr_repository.this.tags["splable-component"] == "my-component"
    error_message = "The component's tag should be on the repository."
  }
}

run "a_policy_is_made_only_when_given" {
  command = plan

  assert {
    condition     = length(aws_ecr_repository_policy.this) == 0
    error_message = "No policy given should make none."
  }
}

run "the_prefix_is_not_written_in_the_name" {
  command = plan

  variables {
    name = "preview/my-component"
  }

  expect_failures = [var.name]
}
