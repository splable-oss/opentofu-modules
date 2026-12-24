variable "name" {
  type        = string
  description = "What the repository holds, in lowercase kebab-case - usually the service name. The preview flag decides whether it is created under the preview/ namespace, so this is the service either way and no caller writes the prefix by hand."

  validation {
    condition     = !startswith(var.name, "preview/")
    error_message = "Do not write the preview/ prefix here - set preview = true and this module composes it, so the two namespaces cannot drift apart."
  }
}

variable "preview" {
  type        = bool
  default     = false
  description = "Whether this repository holds preview images built from unreviewed branch code. On, the repository is created as preview/<name> and preview_expiry_days applies, because a preview image outlives its branch by nothing."
}

variable "preview_prefix" {
  type        = string
  default     = "preview/"
  description = "What a preview repository's name begins with, before the name. preview/ unless branch images go somewhere else."

  validation {
    condition     = can(regex("^([a-z0-9]+([._-][a-z0-9]+)*/)*[a-z0-9]+([._-][a-z0-9]+)*[/_.-]$", var.preview_prefix))
    error_message = "A preview prefix is lowercase, as an ECR name is, and ends with a separator - preview/ or branch-."
  }
}

variable "mutable_tags" {
  type        = list(string)
  default     = ["main"]
  description = <<-EOT
    Tag patterns exempt from immutability, as WILDCARD filters. Everything else
    is fixed to a digest and cannot be reassigned.

    By default `main` is the one tag that moves, pointed at an image already in
    the registry, and every other tag stays where it was pushed. An empty list makes the repository fully IMMUTABLE,
    which is right for a repository nothing promotes into.

    Under plain IMMUTABLE, moving `main` a second time fails with
    ImageTagAlreadyExistsException, which is the failure this default exists to
    avoid meeting at run time.
  EOT

  validation {
    condition     = alltrue([for tag in var.mutable_tags : length(tag) <= 128])
    error_message = "A tag mutability exclusion filter may be at most 128 characters."
  }
}

variable "untagged_expiry_days" {
  type        = number
  default     = 14
  description = "Days before an untagged image is expired. Untagged images are what a re-pushed tag or a replaced manifest leaves behind, and nothing references them, so they are storage nobody asked for. Every repository gets this rule - a repository with no lifecycle policy is the usual reason a registry costs anything."
}

variable "preview_expiry_days" {
  type        = number
  default     = 30
  description = "Days before any image in a preview repository is expired, tagged or not. Only applied when preview is true. Preview images belong to branches that stop existing, and they accumulate beside released images, so they need an end date rather than a cleanup somebody remembers."
}

variable "policy" {
  type        = string
  default     = null
  description = "Repository policy document as JSON, or null for none. This is where cross-account push and pull are granted - another account can use the repository only if this document allows it."
}

variable "force_delete" {
  type        = bool
  default     = false
  description = "Allow Terraform to delete a repository that still holds images. Off by default, so destroying a repository with contents fails loudly rather than taking the images with it."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags on the repository, beyond the provider's default_tags. Splable passes splable-component, naming the component the repository belongs to."
}
