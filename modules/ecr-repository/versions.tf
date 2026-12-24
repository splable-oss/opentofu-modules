terraform {
  required_providers {
    # https://github.com/hashicorp/terraform-provider-aws/releases
    #
    # >= 6.16 is where image_tag_mutability gained IMMUTABLE_WITH_EXCLUSION and
    # the exclusion filter block. Without it the only choices are MUTABLE and
    # IMMUTABLE, and the default needs neither on its own: every tag fixed, and
    # `main` alone able to move.
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.16.0"
    }
  }

  required_version = ">= 1.10.0"
}
