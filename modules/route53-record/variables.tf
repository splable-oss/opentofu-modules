variable "name" {
  type        = string
  description = "The record's name in full, such as my-component.example.com."

  validation {
    condition     = can(regex("^([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+[a-z]+$", var.name))
    error_message = "A name is lowercase DNS labels separated by dots."
  }
}

variable "zone" {
  type        = string
  description = "The hosted zone the record goes in, by name, such as example.com."
}

variable "private_zone" {
  type        = bool
  default     = true
  description = "Whether the zone is private, as a zone of the same name may be both."
}

variable "load_balancer" {
  type        = string
  description = "The name of the load balancer the record aliases."
}

variable "when_missing" {
  type        = string
  default     = "fail"
  description = "What a missing load balancer means: fail refuses the plan; recreate plans no record until it is back, then makes it again."

  validation {
    condition     = contains(["fail", "recreate"], var.when_missing)
    error_message = "when_missing is fail or recreate."
  }
}
