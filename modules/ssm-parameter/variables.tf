variable "component" {
  type        = string
  description = "The component the value belongs to, by name, such as my-component. Named in the description."

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.component))
    error_message = "A component is lowercase alphanumerics separated by single hyphens."
  }
}

variable "name" {
  type        = string
  description = "What the value is, within the component. Named in the description."

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.name))
    error_message = "A name is lowercase alphanumerics separated by single hyphens."
  }
}

variable "value" {
  type        = string
  default     = ""
  description = "The value, making a String. Plain text: it is in the rendered module, in state and in the plan, so nothing secret belongs here. Empty makes a SecureString for the account's owner to set, whose value is never in state."
}

variable "description" {
  type        = string
  default     = ""
  description = "What the value is for, shown in Parameter Store. Empty names the component."
}

variable "path" {
  type        = string
  description = "The parameter's full path, such as /splable/my-component/log-level."

  validation {
    condition     = can(regex("^/splable(/[a-z0-9]+(-[a-z0-9]+)*)+$", var.path))
    error_message = "A path is under /splable/, each segment lowercase alphanumerics separated by single hyphens. SplableWrite, the policy Splable writes with, allows nowhere else."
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
