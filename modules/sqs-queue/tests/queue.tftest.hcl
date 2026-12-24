# What the module creates, against a mocked provider: no credentials, and
# nothing is made.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
}

variables {
  component        = "my-component"
  name             = "my-component-work"
  dead_letter_name = "my-component-work-dead"
}

run "both_queues_are_tagged_with_their_component" {
  command = plan

  assert {
    condition     = aws_sqs_queue.this.tags["splable-component"] == "my-component" && aws_sqs_queue.dead_letter[0].tags["splable-component"] == "my-component"
    error_message = "SplableWrite requires the splable-component tag."
  }
}

run "both_queues_are_named_and_encrypted" {
  command = plan

  assert {
    condition     = aws_sqs_queue.this.name == "my-component-work" && aws_sqs_queue.dead_letter[0].name == "my-component-work-dead"
    error_message = "The queues should have the names given."
  }

  assert {
    condition     = aws_sqs_queue.this.sqs_managed_sse_enabled && aws_sqs_queue.dead_letter[0].sqs_managed_sse_enabled
    error_message = "Both queues should be encrypted."
  }
}

run "the_dead_letter_queue_takes_from_this_queue_alone" {
  command = plan

  assert {
    condition = jsondecode(aws_sqs_queue.dead_letter[0].redrive_allow_policy) == {
      redrivePermission = "byQueue"
      sourceQueueArns   = ["arn:aws:sqs:us-east-1:123456789012:my-component-work"]
    }
    error_message = "The dead-letter queue should name this queue and no other."
  }
}

run "no_dead_letter_name_makes_one_queue" {
  command = plan

  variables {
    dead_letter_name = ""
  }

  assert {
    condition     = length(aws_sqs_queue.dead_letter) == 0 && output.dead_letter_arn == null && output.dead_letter_url == null
    error_message = "There should be no dead-letter queue."
  }
}

run "a_receive_count_of_none_is_refused" {
  command = plan

  variables {
    max_receive_count = 0
  }

  expect_failures = [var.max_receive_count]
}

run "tags_are_added_to_the_modules_own" {
  command = plan

  variables {
    tags = { "cost-centre" = "1234", Name = "mine" }
  }

  assert {
    condition     = alltrue([for q in [aws_sqs_queue.this, aws_sqs_queue.dead_letter[0]] : q.tags["cost-centre"] == "1234" && q.tags["splable-component"] == "my-component"]) && aws_sqs_queue.this.tags["Name"] == "my-component-work"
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
