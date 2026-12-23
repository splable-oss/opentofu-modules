# A component's target group.
#
# **Empty, and named for the binding.** Nothing here registers a target: the
# AWS Load Balancer Controller does, told by a TargetGroupBinding that Splable
# puts in the cluster, and the two meet on the name. Splable gives the name,
# so the module builds none of its own. The target group outlives the load
# balancer, so it finds its VPC by name rather than from the load balancer.
#
# **Tagged with its component.** SplableWrite, the policy that says what
# Splable may change in an account, lets it create a target group only
# carrying splable-component, and change or delete only one that does. Target
# groups made by anybody else are out of its reach.

data "aws_vpc" "this" {
  tags = {
    Name = var.vpc
  }
}

resource "aws_lb_target_group" "this" {
  name        = var.name
  target_type = var.target_type
  vpc_id      = data.aws_vpc.this.id

  # The container's port, which the controller registers: a
  # TargetGroupBinding resolves its Service to the pods' target port.
  port     = var.port
  protocol = "HTTP"

  # Thirty seconds rather than five minutes: every rolling update waits this
  # long for each replaced pod, long after its requests have finished.
  deregistration_delay = 30

  health_check {
    path                = var.health_check_path
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = merge(var.tags, {
    Name                = var.name
    "splable-component" = var.component
  })
}
