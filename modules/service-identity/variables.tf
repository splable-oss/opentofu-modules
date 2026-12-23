variable "name" {
  type        = string
  description = "The role's name, in PascalCase after the component - MyComponent for my-component. Unique in the account whatever the path, so it cannot reuse the name of a role outside /splable/."

  validation {
    condition     = can(regex("^[A-Za-z0-9+=,.@_-]{1,64}$", var.name))
    error_message = "An IAM role name is 1-64 characters of letters, digits and +=,.@_-."
  }
}

variable "description" {
  type        = string
  default     = ""
  description = "What the role is for, shown in IAM. Empty names the namespace and service account."
}

variable "cluster_name" {
  type        = string
  default     = ""
  description = "The EKS cluster the association is made in - by name. Needed only while associate is on."

  validation {
    condition     = !var.associate || var.cluster_name != ""
    error_message = "An association is made in a cluster: name it, or turn associate off."
  }
}

variable "namespace" {
  type        = string
  description = "The namespace of the service account the pods run as. The contract with the component's manifests: the same rendering writes both."
}

variable "service_account" {
  type        = string
  description = "The service account the pods run as."
}

variable "statements" {
  type = list(object({
    sid       = optional(string)
    actions   = list(string)
    resources = list(string)
    conditions = optional(list(object({
      test     = string
      variable = string
      values   = list(string)
    })), [])
  }))
  default     = []
  description = "What the role may do, as Allow statements. SplableBoundary caps the result, so a statement beyond it is accepted here and has no effect there. Empty attaches no policy."
}

variable "associate" {
  type        = bool
  default     = true
  description = "Whether to make the Pod Identity association. The association names the cluster, so it can only exist while the cluster does; off lets the role be changed while the cluster is down, and the next apply with it on puts the association back."
}

variable "discoverable_in" {
  type        = list(string)
  default     = []
  description = "Clusters this role is to be associated in by whatever creates them, rather than by this module: the role is tagged with them, the namespace and the service account, to be found by. For a cluster that is destroyed and made again, whose associations go with it and must be back before its pods start. Only with associate off."

  validation {
    condition     = length(var.discoverable_in) == 0 || !var.associate
    error_message = "A role is associated by this module or with its clusters, never both: turn associate off."
  }

  validation {
    condition     = alltrue([for c in var.discoverable_in : can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", c))])
    error_message = "A cluster is lowercase alphanumerics separated by single hyphens."
  }
}

variable "disable_session_tags" {
  type        = bool
  default     = false
  description = "Pod Identity's session tags are transitive. Set when the role assumes roles in other accounts, whose trust would otherwise need sts:TagSession for tags nothing reads."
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
