# One ECR repository, with three settings a bare aws_ecr_repository gets wrong
# without saying so:
#
# - Tags are mutable by default. A released tag could then be pointed at
#   different bytes, and nobody could say that the image that was tested is the
#   image that runs. Here every tag is fixed once pushed, except the ones
#   mutable_tags names.
# - A repository with no lifecycle policy keeps every image forever, and is
#   charged for them. Here untagged images expire.
# - Images built from unreviewed branches belong in a repository of their own,
#   so that who may push them can be granted apart from released ones. Here
#   preview names that repository, under a prefix the module adds, so no
#   caller writes the prefix into a name.
locals {
  name = var.preview ? "${var.preview_prefix}${var.name}" : var.name

  # IMMUTABLE_WITH_EXCLUSION requires at least one filter, so an empty
  # mutable_tags has to become plain IMMUTABLE rather than an exclusion list of
  # nothing. Both mean "no tag may be reassigned"; only the second is accepted.
  tag_mutability = length(var.mutable_tags) > 0 ? "IMMUTABLE_WITH_EXCLUSION" : "IMMUTABLE"

  # Rule order is evaluation order, and a tagStatus of "any" has to come last:
  # it matches everything, so a rule after it would never be reached.
  untagged_rule = [{
    rulePriority = 1
    description  = "Expire untagged images after ${var.untagged_expiry_days} days."
    selection = {
      tagStatus   = "untagged"
      countType   = "sinceImagePushed"
      countUnit   = "days"
      countNumber = var.untagged_expiry_days
    }
    action = { type = "expire" }
  }]

  preview_rule = var.preview ? [{
    rulePriority = 2
    description  = "Expire every preview image after ${var.preview_expiry_days} days, tagged or not."
    selection = {
      tagStatus   = "any"
      countType   = "sinceImagePushed"
      countUnit   = "days"
      countNumber = var.preview_expiry_days
    }
    action = { type = "expire" }
  }] : []
}

resource "aws_ecr_repository" "this" {
  name                 = local.name
  image_tag_mutability = local.tag_mutability
  force_delete         = var.force_delete
  tags                 = var.tags

  dynamic "image_tag_mutability_exclusion_filter" {
    for_each = var.mutable_tags

    content {
      filter      = image_tag_mutability_exclusion_filter.value
      filter_type = "WILDCARD"
    }
  }

  # AES256 rather than a customer-managed key, stated rather than left to the
  # default so a reader does not have to know what the default is. A KMS key
  # would add a per-key monthly charge and a key policy to keep in step with
  # every account that pulls, for encryption at rest that AES256 already
  # provides.
  encryption_configuration {
    encryption_type = "AES256"
  }

  # Image scanning is deliberately not configured here. AWS's guidance is to
  # set it once for the whole registry, and a setting here as well would be a
  # second place for the same answer to live.
}

resource "aws_ecr_lifecycle_policy" "this" {
  repository = aws_ecr_repository.this.name
  policy     = jsonencode({ rules = concat(local.untagged_rule, local.preview_rule) })
}

resource "aws_ecr_repository_policy" "this" {
  count = var.policy == null ? 0 : 1

  repository = aws_ecr_repository.this.name
  policy     = var.policy
}
