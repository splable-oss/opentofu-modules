# What the module creates, against a mocked provider: no credentials, and
# nothing is made.

mock_provider "aws" {
  mock_data "aws_lbs" {
    defaults = {
      arns = [
        "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/my-alb/0123456789abcdef",
        "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/my-alb-2/0123456789abcdef",
      ]
    }
  }

  mock_data "aws_lb" {
    defaults = {
      internal = true
      tags     = {}
    }
  }

  mock_data "aws_lb_listener" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/my-alb/0123456789abcdef/0123456789abcdef"
    }
  }

  mock_data "aws_ssm_parameter" {
    defaults = {
      value = "a-secret-value"
    }
  }
}

variables {
  component        = "my-component"
  load_balancer    = "my-alb"
  internal         = true
  priority         = 100
  hosts            = ["my-component.example.com"]
  paths            = ["/api*"]
  target_group_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/stable/0123456789abcdef"
}

run "it_routes_and_is_tagged" {
  command = plan

  assert {
    condition     = length(aws_lb_listener_rule.this) == 1 && length(aws_lb_listener_rule.weighted) == 0
    error_message = "It should make one rule."
  }

  assert {
    condition     = aws_lb_listener_rule.this[0].tags["splable-component"] == "my-component"
    error_message = "SplableWrite requires the splable-component tag."
  }

  assert {
    condition     = aws_lb_listener_rule.this[0].priority == 100 && aws_lb_listener_rule.this[0].action[0].target_group_arn == var.target_group_arn
    error_message = "It should forward to the target group at the priority given."
  }

  # The host and the paths, and no header where the load balancer asks for none.
  assert {
    condition     = length(aws_lb_listener_rule.this[0].condition) == 2
    error_message = "It should match the host and the paths alone."
  }
}

run "a_missing_load_balancer_fails" {
  command = plan

  variables {
    load_balancer = "another-alb"
  }

  expect_failures = [data.aws_lbs.all]
}

run "a_missing_load_balancer_can_make_no_rule" {
  command = plan

  variables {
    load_balancer = "another-alb"
    when_missing  = "recreate"
  }

  assert {
    condition     = length(aws_lb_listener_rule.this) == 0 && output.present == false && output.arn == null
    error_message = "There should be no rule while the load balancer is missing."
  }
}

run "the_wrong_scheme_fails" {
  command = plan

  variables {
    internal = false
  }

  expect_failures = [data.aws_lb.this]
}

run "a_required_header_is_matched" {
  command = plan

  override_data {
    target = data.aws_lb.this
    values = {
      internal = true
      tags     = { "splable:origin-header-parameter" = "/my-alb/header" }
    }
  }

  assert {
    condition     = data.aws_ssm_parameter.origin[0].name == "/my-alb/header" && length(aws_lb_listener_rule.this[0].condition) == 3
    error_message = "The rule should match the header the load balancer requires."
  }
}

run "a_weighted_rule_starts_on_the_stable_group" {
  command = plan

  variables {
    weighted                = true
    canary_target_group_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/canary/0123456789abcdef"
  }

  assert {
    condition     = length(aws_lb_listener_rule.weighted) == 1 && length(aws_lb_listener_rule.this) == 0
    error_message = "It should make the weighted rule alone."
  }

  assert {
    condition     = { for g in aws_lb_listener_rule.weighted[0].action[0].forward[0].target_group : g.arn => g.weight } == { (var.target_group_arn) = 100, (var.canary_target_group_arn) = 0 }
    error_message = "Every request should go to the stable group to begin with."
  }

  assert {
    condition     = aws_lb_listener_rule.weighted[0].tags["splable-component"] == "my-component"
    error_message = "SplableWrite requires the splable-component tag."
  }
}

run "a_weighted_rule_needs_a_canary" {
  command = plan

  variables {
    weighted = true
  }

  expect_failures = [aws_lb_listener_rule.weighted]
}

run "patterns_and_expressions_are_not_mixed" {
  command = plan

  variables {
    path_regexes = ["^/api/[^/]+$"]
  }

  expect_failures = [aws_lb_listener_rule.this]
}

run "tags_are_added_to_the_modules_own" {
  command = plan

  variables {
    tags = { "cost-centre" = "1234" }
  }

  assert {
    condition     = aws_lb_listener_rule.this[0].tags["cost-centre"] == "1234" && aws_lb_listener_rule.this[0].tags["splable-component"] == "my-component"
    error_message = "The tags given should be added, and the module's own kept."
  }
}

run "a_weighted_rule_is_tagged_too" {
  command = plan

  variables {
    tags                    = { "cost-centre" = "1234" }
    weighted                = true
    canary_target_group_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/canary/0123456789abcdef"
  }

  assert {
    condition     = aws_lb_listener_rule.weighted[0].tags["cost-centre"] == "1234" && aws_lb_listener_rule.weighted[0].tags["splable-component"] == "my-component"
    error_message = "The tags given should be added, and the module's own kept."
  }
}

run "a_tag_of_splables_is_refused" {
  command = plan

  variables {
    tags = { "splable-component" = "another" }
  }

  expect_failures = [var.tags]
}
