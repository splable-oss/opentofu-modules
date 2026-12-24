# A component's own S3 bucket.
#
# **Named by Splable.** The caller gives the account's bucket prefix, the
# component and the bucket's name within it, and the module ends that with the
# region and the account's alias. Bucket names are unique across all of AWS, so
# the ending is what lets one component have a bucket in each account and
# region. The policies that say what Splable may change, and what a component's
# pods may use, are scoped to the prefix. The bucket is tagged with its
# component as well, which Splable is required to do when it makes one.
#
# **Private, TLS-only and encrypted.** The public access block is set rather
# than left to S3's default for new buckets, a bucket policy refuses any
# request not made over TLS, and objects are encrypted with S3's own key
# (SSE-S3, S3's default), which needs no KMS grant in the component's role.
# ACLs are off: new buckets are BucketOwnerEnforced.
#
# **Its objects outlive a mistaken edit.** Destroying a bucket that still holds
# objects fails, unless force_destroy says the component's objects may go with
# it.

data "aws_region" "current" {}

data "aws_iam_account_alias" "current" {}

locals {
  bucket = "${var.name}-${data.aws_region.current.region}-${data.aws_iam_account_alias.current.account_alias}"
}

data "aws_iam_policy_document" "tls_only" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.this.arn,
      "${aws_s3_bucket.this.arn}/*",
    ]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

locals {
  # Every bucket gets the multipart rule: an upload abandoned part-way is
  # otherwise kept, and charged for, until somebody notices.
  rules = concat(
    [{
      id                      = "abort-incomplete-uploads"
      abort_days              = 7
      transition              = false
      expiration_days         = 0
      noncurrent_days         = 0
      noncurrent_tiering_days = 0
    }],
    var.intelligent_tiering ? [{
      id                      = "intelligent-tiering"
      abort_days              = 0
      transition              = true
      expiration_days         = 0
      noncurrent_days         = 0
      noncurrent_tiering_days = var.versioning ? 1 : 0
    }] : [],
    var.expiration_days > 0 ? [{
      id                      = "expire-objects"
      abort_days              = 0
      transition              = false
      expiration_days         = var.expiration_days
      noncurrent_days         = 0
      noncurrent_tiering_days = 0
    }] : [],
    var.versioning && var.noncurrent_expiration_days > 0 ? [{
      id                      = "expire-noncurrent-versions"
      abort_days              = 0
      transition              = false
      expiration_days         = 0
      noncurrent_days         = var.noncurrent_expiration_days
      noncurrent_tiering_days = 0
    }] : [],
  )
}

resource "aws_s3_bucket" "this" {
  bucket        = local.bucket
  force_destroy = var.force_destroy

  tags = merge(var.tags, {
    "splable-component" = var.component
    Name                = local.bucket
  })

  lifecycle {
    precondition {
      condition     = length(local.bucket) <= 63
      error_message = "The bucket's name, ${local.bucket}, is longer than S3's 63 characters: shorten its name in the intent."
    }
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "this" {
  bucket = aws_s3_bucket.this.id
  policy = data.aws_iam_policy_document.tls_only.json

  # A policy is refused as public until the block is in place.
  depends_on = [aws_s3_bucket_public_access_block.this]
}

# Suspended rather than absent when off, so turning versioning off keeps the
# versions already made, as S3 does, and turning it on again resumes.
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = var.versioning ? "Enabled" : "Suspended"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  dynamic "rule" {
    for_each = local.rules

    content {
      id     = rule.value.id
      status = "Enabled"

      filter {}

      dynamic "abort_incomplete_multipart_upload" {
        for_each = rule.value.abort_days > 0 ? [rule.value.abort_days] : []
        content {
          days_after_initiation = abort_incomplete_multipart_upload.value
        }
      }

      # Day 0, so S3 moves objects between access tiers on observed use
      # rather than a guess. Objects under 128KB are never moved and carry no
      # monitoring charge.
      dynamic "transition" {
        for_each = rule.value.transition ? [0] : []
        content {
          days          = 0
          storage_class = "INTELLIGENT_TIERING"
        }
      }

      dynamic "noncurrent_version_transition" {
        for_each = rule.value.noncurrent_tiering_days > 0 ? [rule.value.noncurrent_tiering_days] : []
        content {
          noncurrent_days = noncurrent_version_transition.value
          storage_class   = "INTELLIGENT_TIERING"
        }
      }

      dynamic "expiration" {
        for_each = rule.value.expiration_days > 0 ? [rule.value.expiration_days] : []
        content {
          days = expiration.value
        }
      }

      dynamic "noncurrent_version_expiration" {
        for_each = rule.value.noncurrent_days > 0 ? [rule.value.noncurrent_days] : []
        content {
          noncurrent_days = noncurrent_version_expiration.value
        }
      }
    }
  }

  # Lifecycle rules on noncurrent versions need versioning set first.
  depends_on = [aws_s3_bucket_versioning.this]
}
