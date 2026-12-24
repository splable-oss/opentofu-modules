variable "component" {
  type        = string
  description = "The component the cache belongs to, by name, such as my-component. Its splable-component tag, which SplableCacheWrite requires when the cache is made and SplableBoundary when a pod connects."

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.component))
    error_message = "A component is lowercase alphanumerics separated by single hyphens."
  }
}

variable "name" {
  type        = string
  description = "The cache's name, the component and the cache's name within it, such as my-component-sessions. Its user and user group take it too, and a pod signs its token for it."

  validation {
    condition     = can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.name)) && length(var.name) <= 40
    error_message = "A cache's name starts with a letter, is lowercase letters and digits in words joined by single hyphens, and is at most 40 characters."
  }
}

variable "vpc" {
  type        = string
  description = "The Name tag of the VPC the cache goes in: the one the component's cluster is in."
}

variable "subnets" {
  type = object({
    tag   = string
    value = string
  })
  default     = { tag = "Name", value = "Secure*" }
  description = "The tag, and its value or a pattern, of the subnets the cache goes in. By default, those whose Name starts with Secure."
}

variable "client_subnets" {
  type = object({
    tag   = string
    value = string
  })
  default     = { tag = "kubernetes.io/role/internal-elb", value = "1" }
  description = "The tag, and its value or a pattern, of the subnets the cache admits connections from: where the cluster's pods are. By default, those tagged for internal load balancers."
}

variable "major_engine_version" {
  type        = string
  default     = "8"
  description = "Valkey's major version. IAM auth needs 7 or later."

  validation {
    condition     = can(regex("^[0-9]+$", var.major_engine_version)) && tonumber(var.major_engine_version) >= 7
    error_message = "major_engine_version is a whole number, 7 or later."
  }
}

variable "max_data_storage_gb" {
  type        = number
  default     = 1
  description = "The most the cache may hold, in GB: what its bill for storage is bounded by. A write past it is refused."

  validation {
    condition     = var.max_data_storage_gb >= 1 && var.max_data_storage_gb <= 5000 && floor(var.max_data_storage_gb) == var.max_data_storage_gb
    error_message = "max_data_storage_gb is a whole number from 1 to 5000."
  }
}

variable "max_ecpu_per_second" {
  type        = number
  default     = 5000
  description = "The most ElastiCache Processing Units the cache may use a second - about one a simple read or write of a kilobyte. Requests past it are throttled."

  validation {
    condition     = var.max_ecpu_per_second >= 1000 && var.max_ecpu_per_second <= 15000000 && floor(var.max_ecpu_per_second) == var.max_ecpu_per_second
    error_message = "max_ecpu_per_second is a whole number from 1000 to 15000000."
  }
}

variable "snapshot_retention_days" {
  type        = number
  default     = 0
  description = "Days a daily snapshot is kept. 0 takes none: what a cache holds is meant to be rebuilt from elsewhere."

  validation {
    condition     = var.snapshot_retention_days >= 0 && var.snapshot_retention_days <= 35 && floor(var.snapshot_retention_days) == var.snapshot_retention_days
    error_message = "snapshot_retention_days is a whole number from 0 to 35."
  }
}

variable "daily_snapshot_time" {
  type        = string
  default     = "17:00"
  description = "When the daily snapshot starts, HH:MM in UTC, with snapshot_retention_days above 0."

  validation {
    condition     = can(regex("^([01][0-9]|2[0-3]):[0-5][0-9]$", var.daily_snapshot_time))
    error_message = "daily_snapshot_time is HH:MM in UTC."
  }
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
