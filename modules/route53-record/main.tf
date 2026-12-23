# A component's own name, an alias record to a load balancer it does not own.
#
# **The load balancer may be missing**, as in lb-listener-rule beside this:
# when_missing fail refuses the plan; recreate plans the record away while it
# is gone - an alias to a destroyed load balancer answers nothing - and makes
# it again, to the new one's address, on the first apply after it is back.
#
# **Never another's record.** allow_overwrite is off, so a name something
# else already holds fails the apply rather than being taken over.

locals {
  found = [
    for arn in data.aws_lbs.all.arns : arn
    if regex("loadbalancer/[a-z]+/([^/]+)/", arn)[0] == var.load_balancer
  ]
  present = length(local.found) == 1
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
}

data "aws_route53_zone" "this" {
  name         = var.zone
  private_zone = var.private_zone
}

resource "aws_route53_record" "this" {
  count = local.present ? 1 : 0

  zone_id         = data.aws_route53_zone.this.zone_id
  name            = var.name
  type            = "A"
  allow_overwrite = false

  alias {
    name                   = data.aws_lb.this[0].dns_name
    zone_id                = data.aws_lb.this[0].zone_id
    evaluate_target_health = true
  }
}
