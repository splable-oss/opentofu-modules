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
      dns_name = "my-alb-123.us-east-1.elb.amazonaws.com"
      zone_id  = "Z0123456789LB"
    }
  }

  mock_data "aws_route53_zone" {
    defaults = {
      zone_id = "Z0123456789ZONE"
    }
  }
}

variables {
  name          = "my-component.example.com"
  zone          = "example.com"
  load_balancer = "my-alb"
}

run "it_points_at_the_load_balancer" {
  command = plan

  assert {
    condition = (
      aws_route53_record.this[0].name == "my-component.example.com" &&
      aws_route53_record.this[0].zone_id == "Z0123456789ZONE" &&
      aws_route53_record.this[0].alias[0].name == "my-alb-123.us-east-1.elb.amazonaws.com"
    )
    error_message = "The record should be an alias to the load balancer found."
  }
}

# SplableDnsWrite allows A records and no other type, and cannot tell whose they
# are, so never taking one over is held here.
run "it_is_an_a_record_that_replaces_nothing" {
  command = plan

  assert {
    condition     = aws_route53_record.this[0].type == "A" && aws_route53_record.this[0].allow_overwrite == false
    error_message = "It should be an A record, and never overwrite one."
  }
}

run "a_missing_load_balancer_fails" {
  command = plan

  variables {
    load_balancer = "another-alb"
  }

  expect_failures = [data.aws_lbs.all]
}

run "a_missing_load_balancer_can_make_no_record" {
  command = plan

  variables {
    load_balancer = "another-alb"
    when_missing  = "recreate"
  }

  assert {
    condition     = length(aws_route53_record.this) == 0 && output.present == false && output.fqdn == null
    error_message = "There should be no record while the load balancer is missing."
  }
}
