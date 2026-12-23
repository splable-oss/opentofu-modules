# A component's configuration value, as one parameter in Parameter Store.
#
# **The path is given, and is under /splable/.** Splable names everything it
# creates in one place and passes the path in, so no naming rule lives here.
# SplableWrite, the policy that says what Splable may change in an account,
# allows it to write parameters only under /splable/. A path anywhere else
# would be refused at apply, after a plan that looked fine, so the variable's
# validation refuses it at plan instead.
#
# **Two kinds, never both.** With a value it is a String: the value is in the
# component's intent, the plan and state, so it is configuration and never a
# secret. Without one it is a SecureString for the account's owner to set. It
# is created holding a placeholder, written once through `value_wo`, which
# Terraform and OpenTofu never store in state or plan, and never written
# again. So the value set with `aws ssm put-parameter --overwrite` is neither
# replaced nor read into state.

locals {
  secure = var.value == ""
  description = var.description != "" ? var.description : (
    local.secure
    ? "${var.component}'s ${var.name}, created by Splable for you to set."
    : "${var.component}'s ${var.name}, written by Splable."
  )
}

resource "aws_ssm_parameter" "this" {
  count = local.secure ? 0 : 1

  name        = var.path
  type        = "String"
  value       = var.value
  description = local.description
  tags        = var.tags
}

resource "aws_ssm_parameter" "secure" {
  count = local.secure ? 1 : 0

  name        = var.path
  type        = "SecureString"
  description = local.description
  tags        = var.tags

  # What the component reads until the real value is set. Write-only, and
  # its version never moves, so it is written at creation and never again.
  value_wo         = "unset: put the value with aws ssm put-parameter --overwrite"
  value_wo_version = 1
}

# A String made before the module took two kinds, at its address then.
# Without this every existing parameter would be destroyed and made again.
moved {
  from = aws_ssm_parameter.this
  to   = aws_ssm_parameter.this[0]
}
