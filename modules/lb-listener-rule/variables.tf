variable "component" {
  type        = string
  description = "The component the rule routes to, by name, such as my-component. Tagged as splable-component, which SplableWrite requires."

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.component))
    error_message = "A component is lowercase alphanumerics separated by single hyphens."
  }
}

variable "load_balancer" {
  type        = string
  description = "The name of the load balancer the rule goes on."
}

variable "internal" {
  type        = bool
  description = "Whether the load balancer is internal, as the route states it: the plan fails when its scheme in AWS is not what is stated."
}

variable "port" {
  type        = number
  default     = 443
  description = "The port of the listener the rule goes on."
}

variable "when_missing" {
  type        = string
  default     = "fail"
  description = "What a missing load balancer means: fail refuses the plan; recreate plans no rule until it is back, then makes it again."

  validation {
    condition     = contains(["fail", "recreate"], var.when_missing)
    error_message = "when_missing is fail or recreate."
  }
}

variable "priority" {
  type        = number
  description = "The rule's priority on the listener, unique there. Lower is matched first."

  validation {
    condition     = var.priority >= 1 && var.priority <= 50000 && floor(var.priority) == var.priority
    error_message = "A priority is a whole number between 1 and 50000."
  }
}

variable "hosts" {
  type        = list(string)
  description = "The names the rule matches, in full, such as my-component.example.com."

  validation {
    condition     = length(var.hosts) > 0
    error_message = "A rule matches at least one host."
  }
}

variable "paths" {
  type        = list(string)
  default     = []
  description = "The path patterns the rule matches on those hosts, such as /api*. Empty matches every path."

  # ELB's limit: five values across a rule's conditions.
  validation {
    condition     = length(var.hosts) + length(var.paths) <= 5
    error_message = "A rule matches at most five hosts and paths together."
  }
}

variable "path_regexes" {
  type        = list(string)
  default     = []
  description = "Regular expressions the path must match on those hosts, in place of paths, such as ^/v1/users/[^/]+/settings$. A pattern's * matches a /, so it cannot hold a match to one path segment; a regular expression can."

  validation {
    condition     = alltrue([for r in var.path_regexes : length(r) <= 128 && can(regexall(r, ""))])
    error_message = "A path regular expression is at most 128 characters, ELB's limit, and must parse."
  }
}

variable "target_group_arn" {
  type        = string
  description = "The target group the rule forwards to."
}

variable "canary_target_group_arn" {
  type        = string
  default     = null
  description = "A canary's target group: the rule forwards to it beside target_group_arn, at weight 0, and leaves the weights for the canary to set. Read only when weighted is true."
}

variable "weighted" {
  type        = bool
  default     = false
  description = "Whether the rule is a weighted canary's, forwarding to canary_target_group_arn as well. Given apart from the ARN because it decides which rule exists: on a first release the canary group is made in the same run, so its ARN is unknown when the plan is made."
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
