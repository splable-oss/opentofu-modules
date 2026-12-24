variable "component" {
  type        = string
  description = "The component the queue belongs to, by name, such as my-component. Its splable-component tag, which SplableWrite and SplableBoundary scope to."

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.component))
    error_message = "A component is lowercase alphanumerics separated by single hyphens."
  }
}

variable "name" {
  type        = string
  description = "The queue's name, such as my-component-work."

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,80}$", var.name))
    error_message = "An SQS queue name is 1-80 letters, digits, hyphens and underscores."
  }
}

variable "dead_letter_name" {
  type        = string
  default     = ""
  description = "The dead-letter queue's name. Empty makes none, and a message is retried until it expires."

  validation {
    condition     = var.dead_letter_name == "" || can(regex("^[A-Za-z0-9_-]{1,80}$", var.dead_letter_name))
    error_message = "An SQS queue name is 1-80 letters, digits, hyphens and underscores."
  }
}

variable "max_receive_count" {
  type        = number
  default     = 5
  description = "How many times a message is received without being deleted before it moves to the dead-letter queue. Only used with one."

  validation {
    condition     = var.max_receive_count >= 1 && var.max_receive_count <= 1000
    error_message = "SQS takes a max receive count from 1 to 1000."
  }
}

variable "message_retention_seconds" {
  type        = number
  default     = 345600
  description = "How long a message is kept before it expires - four days by default, SQS's own."

  validation {
    condition     = var.message_retention_seconds >= 60 && var.message_retention_seconds <= 1209600
    error_message = "SQS keeps a message from 60 seconds to 14 days."
  }
}

variable "dead_letter_retention_seconds" {
  type        = number
  default     = 1209600
  description = "How long a message is kept in the dead-letter queue - fourteen days, the most SQS allows, so a failure can be looked at after a weekend. A message's age counts from when it was first sent, so this is longer than message_retention_seconds."

  validation {
    condition     = var.dead_letter_retention_seconds >= 60 && var.dead_letter_retention_seconds <= 1209600
    error_message = "SQS keeps a message from 60 seconds to 14 days."
  }
}

variable "visibility_timeout_seconds" {
  type        = number
  default     = 30
  description = "How long a received message is hidden from other receivers before it is offered again, unless deleted. Longer than the work one message takes."

  validation {
    condition     = var.visibility_timeout_seconds >= 0 && var.visibility_timeout_seconds <= 43200
    error_message = "SQS takes a visibility timeout from 0 to 12 hours."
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
