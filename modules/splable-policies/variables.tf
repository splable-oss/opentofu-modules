variable "write" {
  type        = bool
  default     = false
  description = "Whether to make SplableBoundary, SplableWrite and SplableCacheWrite, for an account your components run in. Off by default, since writing is opted into."
}

variable "registry_write" {
  type        = bool
  default     = false
  description = "Whether to make SplableRegistryWrite, for the account that holds your components' images."
}

variable "bucket_prefix" {
  type        = string
  default     = ""
  description = "What the name of every bucket Splable makes begins with, and the only buckets SplableBucketWrite and SplableBoundary reach. Empty makes no SplableBucketWrite. Needs write."

  validation {
    condition     = var.bucket_prefix == "" || can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.bucket_prefix)) && length(var.bucket_prefix) <= 20
    error_message = "A bucket prefix is at most 20 lowercase letters and digits in hyphenated words, or empty."
  }
}

variable "dns_names" {
  type        = list(string)
  default     = []
  description = "The DNS names Splable may make and change A records for, such as *.apps.example.com. A leading *. covers every name under a domain, at any depth, and not the domain itself. Empty makes no SplableDnsWrite. Needs write."

  validation {
    condition     = alltrue([for n in var.dns_names : can(regex("^(\\*\\.)?([a-z0-9_]([a-z0-9_-]*[a-z0-9_])?\\.)+[a-z]+$", n))])
    error_message = "A name is lowercase DNS labels separated by dots, with no trailing dot, and may begin with *. for every name under it."
  }
}
