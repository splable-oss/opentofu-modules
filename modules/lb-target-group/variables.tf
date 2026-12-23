variable "component" {
  type        = string
  description = "The component the target group serves, by name, such as my-component. Tagged as splable-component, which SplableWrite requires."

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.component))
    error_message = "A component is lowercase alphanumerics separated by single hyphens."
  }
}

variable "name" {
  type        = string
  description = "The target group's name, which the TargetGroupBinding names."

  validation {
    condition     = can(regex("^[a-zA-Z0-9]([a-zA-Z0-9-]{0,30}[a-zA-Z0-9])?$", var.name))
    error_message = "A target group name is at most 32 alphanumerics and hyphens, beginning and ending with an alphanumeric."
  }
}

variable "vpc" {
  type        = string
  description = "The Name tag of the VPC the load balancer and the pods are in."
}

variable "port" {
  type        = number
  description = "The container port the pods serve on."

  validation {
    condition     = var.port >= 1 && var.port <= 65535
    error_message = "A port is between 1 and 65535."
  }
}

variable "health_check_path" {
  type        = string
  description = "The path the load balancer checks, answered 200 by a healthy pod."

  validation {
    condition     = startswith(var.health_check_path, "/")
    error_message = "A health check path begins with /."
  }
}

variable "target_type" {
  type        = string
  default     = "ip"
  description = "ip, registering pods by their VPC address (the VPC CNI), or instance, registering nodes."

  validation {
    condition     = contains(["ip", "instance"], var.target_type)
    error_message = "A target type is ip or instance."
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
