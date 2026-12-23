# What the module creates, against a mocked provider: no credentials, and
# nothing is made.

mock_provider "aws" {
  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }

  mock_data "aws_iam_account_alias" {
    defaults = {
      account_alias = "acme-dev"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{}"
    }
  }

  mock_resource "aws_s3_bucket" {
    defaults = {
      arn = "arn:aws:s3:::acme-my-component-uploads-us-east-1-acme-dev"
    }
  }
}

variables {
  component = "my-component"
  name      = "acme-my-component-uploads"
}

run "it_is_named_and_tagged" {
  command = plan

  assert {
    condition     = aws_s3_bucket.this.bucket == "acme-my-component-uploads-us-east-1-acme-dev"
    error_message = "The name should end with the region and the account's alias."
  }

  assert {
    condition     = aws_s3_bucket.this.tags["splable-component"] == "my-component"
    error_message = "Splable may not make a bucket without the splable-component tag."
  }
}

run "it_is_private" {
  command = plan

  assert {
    condition = (
      aws_s3_bucket_public_access_block.this.block_public_acls &&
      aws_s3_bucket_public_access_block.this.block_public_policy &&
      aws_s3_bucket_public_access_block.this.ignore_public_acls &&
      aws_s3_bucket_public_access_block.this.restrict_public_buckets
    )
    error_message = "All public access should be blocked."
  }
}

# Applied, against the mock, since the policy names the bucket's ARN.
run "it_refuses_requests_without_tls" {
  assert {
    condition = (
      data.aws_iam_policy_document.tls_only.statement[0].effect == "Deny" &&
      one(data.aws_iam_policy_document.tls_only.statement[0].actions) == "s3:*" &&
      length(data.aws_iam_policy_document.tls_only.statement[0].resources) == 2 &&
      one(data.aws_iam_policy_document.tls_only.statement[0].condition).variable == "aws:SecureTransport" &&
      one(one(data.aws_iam_policy_document.tls_only.statement[0].condition).values) == "false"
    )
    error_message = "Every request made without TLS should be denied."
  }
}

run "objects_are_kept_by_default" {
  command = plan

  assert {
    condition     = aws_s3_bucket.this.force_destroy == false
    error_message = "Removing a bucket that holds objects should fail by default."
  }

  assert {
    condition     = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Enabled"
    error_message = "Earlier versions should be kept by default."
  }

  assert {
    condition     = !contains([for r in aws_s3_bucket_lifecycle_configuration.this.rule : r.id], "expire-objects")
    error_message = "Objects should not expire unless told to."
  }
}

run "versioning_off_suspends_it" {
  command = plan

  variables {
    versioning = false
  }

  assert {
    condition     = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Suspended"
    error_message = "Turning versioning off should keep the versions already made."
  }
}

run "a_name_too_long_is_refused" {
  command = plan

  variables {
    name = "acme-my-component-with-a-name-that-is-too-long"
  }

  expect_failures = [aws_s3_bucket.this]
}

run "tags_are_added_to_the_modules_own" {
  command = plan

  variables {
    tags = { "cost-centre" = "1234", Name = "mine" }
  }

  assert {
    condition     = aws_s3_bucket.this.tags["cost-centre"] == "1234" && aws_s3_bucket.this.tags["splable-component"] == "my-component" && aws_s3_bucket.this.tags["Name"] == aws_s3_bucket.this.bucket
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
