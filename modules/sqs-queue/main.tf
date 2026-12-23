# A component's SQS queue.
#
# **Named by Splable, tagged with its component.** Splable gives both names, so
# the module builds none of its own. SplableWrite, the policy that says what
# Splable may change in an account, lets it create a queue only carrying
# splable-component, and change or delete only one that does. SplableBoundary,
# the limit on every role Splable makes, lets a pod use only queues that carry
# the tag, and the pod's own role names which of them.
#
# **A dead-letter queue unless told otherwise.** A message received
# max_receive_count times without being deleted moves there rather than
# being retried forever, and the dead-letter queue accepts redrives from this
# queue alone. That is set as it is made, from the queue's ARN, rather than by
# a second call afterwards, which SplableWrite holds to the queue's tag and so
# refuses until the tag is visible. Encrypted with SQS's own key, which needs
# no KMS grant in the consuming role.

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  tags = merge(var.tags, {
    "splable-component" = var.component
  })

  # Known before the queue exists, so the dead-letter queue can name it.
  queue_arn = "arn:aws:sqs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:${var.name}"
}

resource "aws_sqs_queue" "dead_letter" {
  count = var.dead_letter_name == "" ? 0 : 1

  name                      = var.dead_letter_name
  message_retention_seconds = var.dead_letter_retention_seconds
  sqs_managed_sse_enabled   = true

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [local.queue_arn]
  })

  tags = merge(local.tags, { Name = var.dead_letter_name })
}

resource "aws_sqs_queue" "this" {
  name                       = var.name
  message_retention_seconds  = var.message_retention_seconds
  visibility_timeout_seconds = var.visibility_timeout_seconds
  sqs_managed_sse_enabled    = true

  redrive_policy = var.dead_letter_name == "" ? null : jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dead_letter[0].arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = merge(local.tags, { Name = var.name })
}
