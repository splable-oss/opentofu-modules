variable "component" {
  type        = string
  description = "The component the bucket belongs to, by name, such as my-component. Its splable-component tag, which Splable may not make a bucket without."

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.component))
    error_message = "A component is lowercase alphanumerics separated by single hyphens."
  }
}

variable "name" {
  type        = string
  description = "The bucket's name before its region and account alias, the account's bucket prefix, the component and the bucket's name within it. acme-my-component-uploads makes acme-my-component-uploads-us-east-1-acme-dev."

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.name)) && length(var.name) <= 50
    error_message = "A bucket's name before its region and alias is lowercase letters and digits in words joined by single hyphens, at most 50 characters."
  }
}

variable "force_destroy" {
  type        = bool
  default     = false
  description = "Destroy the bucket with its objects, every version of them. Off by default, so removing a bucket that still holds objects fails rather than losing them."
}

variable "versioning" {
  type        = bool
  default     = true
  description = "Keep the earlier versions of an overwritten or deleted object, so one can be recovered. Turning it off suspends versioning: the versions kept so far stay."
}

variable "noncurrent_expiration_days" {
  type        = number
  default     = 30
  description = "Days an earlier version is kept once replaced or deleted, with versioning on. 0 keeps them for as long as the bucket exists."

  validation {
    condition     = var.noncurrent_expiration_days >= 0 && var.noncurrent_expiration_days <= 3650 && floor(var.noncurrent_expiration_days) == var.noncurrent_expiration_days
    error_message = "noncurrent_expiration_days is a whole number of days from 0 to 3650."
  }
}

variable "expiration_days" {
  type        = number
  default     = 0
  description = "Days an object is kept after it is written, then deleted - for exports or reports nobody needs later. 0 keeps objects until something deletes them."

  validation {
    condition     = var.expiration_days >= 0 && var.expiration_days <= 3650 && floor(var.expiration_days) == var.expiration_days
    error_message = "expiration_days is a whole number of days from 0 to 3650."
  }
}

variable "intelligent_tiering" {
  type        = bool
  default     = true
  description = "Move objects to Intelligent-Tiering as they are written, so S3 moves them between access tiers on observed use. Objects under 128KB are never moved and carry no monitoring charge."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags to add to everything the module makes that can hold one. A tag the module sets itself keeps the module's value."

  validation {
    condition     = alltrue([for k in keys(var.tags) : !startswith(k, "splable-") && !startswith(k, "aws:")])
    error_message = "Tags beginning splable- are how Splable knows what it made, and those beginning aws: are AWS's own."
  }
}
