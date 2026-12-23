locals {
  parameter = local.secure ? aws_ssm_parameter.secure[0] : aws_ssm_parameter.this[0]
}

output "name" {
  value       = local.parameter.name
  description = "The parameter's full path, under /splable/."
}

output "arn" {
  value       = local.parameter.arn
  description = "The parameter's ARN, for a role's grant to read it."
}

output "version" {
  value       = local.parameter.version
  description = "Incremented on each change of value - for a SecureString, each time its value is set."
}

output "secure" {
  value       = local.secure
  description = "Whether it is a SecureString for the account's owner to set, rather than a String with the value given."
}
