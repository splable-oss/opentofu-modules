terraform {
  required_providers {
    # https://github.com/hashicorp/terraform-provider-aws/releases
    #
    # The oldest version it is supported on.
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.42.0"
    }
  }

  # Splable runs it with OpenTofu, and it works with Terraform too. 1.11 is
  # where both take write-only arguments, which the SecureString's value is.
  required_version = ">= 1.11.0"
}
