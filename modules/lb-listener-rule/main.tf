# A component's route on a load balancer it does not own.
#
# **Tagged with its component.** SplableWrite, the policy that says what
# Splable may change in an account, lets it create a rule only carrying
# splable-component, and change or delete only one that does. Rules made by
# anybody else are out of its reach.
#
# **The load balancer may be missing.** It is found by name, and one can be
# destroyed under the rule, taking its listeners and every rule on them.
# when_missing says what that means. fail refuses the plan, naming the load
# balancer. recreate plans no rule while it is gone and makes it again on the
# first apply after it is back. Looked up from every load balancer's ARN
# rather than by name, since a lookup by name fails rather than finding
# nothing.
#
# **The scheme is stated, and checked.** A route says whether the load
# balancer it is on is internal, and the plan fails when AWS says otherwise.
# So a rule meant to be internal is never put on an internet-facing load
# balancer, or the reverse, whatever name the settings give it. Only while the
# load balancer is there: a missing one has no scheme to check, and gets no
# rule.
#
# **A load balancer may require a header of every rule.** One behind
# CloudFront admits CloudFront's addresses, which every distribution shares,
# so it can also refuse requests without a secret header that only its own
# distribution sends. ALB rules cannot refuse what lacks a header, only match
# what has it, so each forwarding rule carries the header as a condition. The
# load balancer says so itself with a tag naming the SSM parameter that holds
# the value; a route needs no setting to get it, and one on a load balancer
# without the tag is unchanged. The header is a fifth condition value beside
# the host and paths, which is why Splable puts at most three paths in a rule.
#
# **Paths are patterns or regular expressions.** A pattern's * matches a /
# as readily as any other character, so /v1/users/*/settings* also matches
# /v1/users/a/files/settings.txt, and which of two components' rules wins is
# down to priority. A path with a segment that varies is matched with
# path_regexes instead, whose [^/]+ cannot run into the next one. A rule takes
# one path condition, so one or the other, and each counts against the same
# five values.
#
# **A canary may weight the rule.** With weighted, the rule forwards to
# canary_target_group_arn as well as target_group_arn, the canary at weight
# 0, and leaves the weights to whatever runs the canary - Argo Rollouts' ALB
# rule traffic router - by ignoring changes to its action. It is a resource of
# its own, since ignore_changes cannot be switched by a variable: turning the
# canary group on or off makes the rule again, which drops the route for the
# seconds between the old rule going and the new one being made at the same
# priority.
#
# **The priority is given.** Priorities are unique per listener and decide
# which of two overlapping rules wins, so Splable chooses one from a band it
# reserves and refuses a collision before anything is applied.

locals {
  found = [
    for arn in data.aws_lbs.all.arns : arn
    if regex("loadbalancer/[a-z]+/([^/]+)/", arn)[0] == var.load_balancer
  ]
  present = length(local.found) == 1

  origin_parameter = local.present ? lookup(data.aws_lb.this[0].tags, "splable:origin-header-parameter", null) : null
}

data "aws_lbs" "all" {
  lifecycle {
    postcondition {
      condition     = var.when_missing == "recreate" || length([for arn in self.arns : arn if regex("loadbalancer/[a-z]+/([^/]+)/", arn)[0] == var.load_balancer]) == 1
      error_message = "No load balancer named ${var.load_balancer}, and when_missing is fail."
    }
  }
}

data "aws_lb" "this" {
  count = local.present ? 1 : 0

  arn = local.found[0]

  lifecycle {
    postcondition {
      condition     = self.internal == var.internal
      error_message = "Load balancer ${var.load_balancer} is ${self.internal ? "internal" : "internet-facing"}, and the route states it is ${var.internal ? "internal" : "internet-facing"}."
    }
  }
}

data "aws_ssm_parameter" "origin" {
  count = local.origin_parameter == null ? 0 : 1

  name = local.origin_parameter
}

data "aws_lb_listener" "this" {
  count = local.present ? 1 : 0

  load_balancer_arn = data.aws_lb.this[0].arn
  port              = var.port
}

resource "aws_lb_listener_rule" "this" {
  count = local.present && !var.weighted ? 1 : 0

  listener_arn = data.aws_lb_listener.this[0].arn
  priority     = var.priority

  condition {
    host_header {
      values = var.hosts
    }
  }

  dynamic "condition" {
    for_each = length(var.paths) > 0 ? [var.paths] : []

    content {
      path_pattern {
        values = condition.value
      }
    }
  }

  dynamic "condition" {
    for_each = length(var.path_regexes) > 0 ? [var.path_regexes] : []

    content {
      path_pattern {
        regex_values = condition.value
      }
    }
  }

  dynamic "condition" {
    for_each = data.aws_ssm_parameter.origin

    content {
      http_header {
        http_header_name = "x-origin-verify"
        values           = [condition.value.value]
      }
    }
  }

  action {
    type             = "forward"
    target_group_arn = var.target_group_arn
  }

  tags = merge(var.tags, {
    "splable-component" = var.component
  })

  lifecycle {
    precondition {
      condition     = var.canary_target_group_arn == null
      error_message = "canary_target_group_arn is given but weighted is false, so the rule would ignore it: set weighted = true for a weighted canary."
    }

    # A rule has one path condition, matching patterns or regular
    # expressions; and ELB's five values count both.
    precondition {
      condition     = length(var.paths) == 0 || length(var.path_regexes) == 0
      error_message = "A rule matches paths or path_regexes, not both."
    }

    precondition {
      condition     = length(var.hosts) + length(var.path_regexes) <= 5
      error_message = "A rule matches at most five hosts and paths together."
    }

    precondition {
      condition     = local.origin_parameter == null || length(var.hosts) + length(var.paths) + length(var.path_regexes) <= 4
      error_message = "Load balancer ${var.load_balancer} requires an origin header of every rule, which leaves room for four hosts and paths, and this rule has ${length(var.hosts) + length(var.paths) + length(var.path_regexes)}."
    }
  }
}

# A weighted rule's two target groups, whose change makes the rule again.
resource "terraform_data" "weighted_groups" {
  count = var.weighted ? 1 : 0

  input = [var.target_group_arn, var.canary_target_group_arn]
}

resource "aws_lb_listener_rule" "weighted" {
  count = local.present && var.weighted ? 1 : 0

  listener_arn = data.aws_lb_listener.this[0].arn
  priority     = var.priority

  condition {
    host_header {
      values = var.hosts
    }
  }

  dynamic "condition" {
    for_each = length(var.paths) > 0 ? [var.paths] : []

    content {
      path_pattern {
        values = condition.value
      }
    }
  }

  dynamic "condition" {
    for_each = length(var.path_regexes) > 0 ? [var.path_regexes] : []

    content {
      path_pattern {
        regex_values = condition.value
      }
    }
  }

  dynamic "condition" {
    for_each = data.aws_ssm_parameter.origin

    content {
      http_header {
        http_header_name = "x-origin-verify"
        values           = [condition.value.value]
      }
    }
  }

  # Made with every request to the stable group; Argo Rollouts' traffic
  # router moves the weights from there during a canary.
  action {
    type = "forward"

    forward {
      target_group {
        arn    = var.target_group_arn
        weight = 100
      }

      target_group {
        arn    = var.canary_target_group_arn
        weight = 0
      }
    }
  }

  tags = merge(var.tags, {
    "splable-component" = var.component
  })

  lifecycle {
    # The weights are the canary's to set, so a plan does not put them back.
    # That would also hide a target group changing under the rule, so the
    # rule is made again when either group's ARN changes.
    ignore_changes       = [action]
    replace_triggered_by = [terraform_data.weighted_groups]

    precondition {
      condition     = var.canary_target_group_arn != null
      error_message = "weighted is true but canary_target_group_arn is not given: a weighted rule forwards to both groups."
    }

    # A rule has one path condition, matching patterns or regular
    # expressions; and ELB's five values count both.
    precondition {
      condition     = length(var.paths) == 0 || length(var.path_regexes) == 0
      error_message = "A rule matches paths or path_regexes, not both."
    }

    precondition {
      condition     = length(var.hosts) + length(var.path_regexes) <= 5
      error_message = "A rule matches at most five hosts and paths together."
    }

    precondition {
      condition     = local.origin_parameter == null || length(var.hosts) + length(var.paths) + length(var.path_regexes) <= 4
      error_message = "Load balancer ${var.load_balancer} requires an origin header of every rule, which leaves room for four hosts and paths, and this rule has ${length(var.hosts) + length(var.paths) + length(var.path_regexes)}."
    }
  }
}
