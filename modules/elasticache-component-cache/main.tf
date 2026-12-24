# A component's own Valkey cache, on ElastiCache Serverless.
#
# **One cache per component, reached as one IAM user.** The cache, its user
# and its user group share the name Splable gives - the component and the
# cache's name within it - and IAM auth needs a user's name and id to be the
# same. The user may run every command on every key: the cache is the
# component's alone. A pod connects by signing a token with its own role,
# which SplableBoundary, the limit on every role Splable makes, allows only
# for caches and users carrying splable-component. A Valkey user group needs
# no default user, so there is no password anywhere.
#
# **In one set of subnets, reached from another.** The cache goes in the
# subnets kept for data, and its security group admits the ranges of the
# subnets the pods are in. It admits ranges rather than the cluster's own
# security group, whose id changes whenever the cluster is made again. Both
# sets are found by the tags the caller names.
#
# **Tagged with its component**, which SplableCacheWrite, the policy that says
# what Splable may change about caches, requires of the cache, its user, its
# user group and its security group when each is made.

data "aws_vpc" "this" {
  tags = {
    Name = var.vpc
  }
}

data "aws_subnets" "cache" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.this.id]
  }

  filter {
    name   = "tag:${var.subnets.tag}"
    values = [var.subnets.value]
  }
}

data "aws_subnets" "clients" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.this.id]
  }

  filter {
    name   = "tag:${var.client_subnets.tag}"
    values = [var.client_subnets.value]
  }
}

data "aws_subnet" "clients" {
  for_each = toset(data.aws_subnets.clients.ids)
  id       = each.value
}

locals {
  tags = merge(var.tags, {
    "splable-component" = var.component
    Name                = var.name
  })

  # Valkey's port, and the one its serverless reader endpoint listens on.
  ports = [6379, 6380]
}

resource "aws_security_group" "this" {
  name        = "cache-${var.name}"
  description = "Valkey for ${var.name}, a cache of ${var.component}, from the private tier"
  vpc_id      = data.aws_vpc.this.id
  tags        = local.tags

  lifecycle {
    precondition {
      condition     = length(data.aws_subnets.cache.ids) > 0
      error_message = "No subnet in VPC ${var.vpc} has tag ${var.subnets.tag} = ${var.subnets.value}, so the cache has nowhere to go: correct the environment's caches setting."
    }
    precondition {
      condition     = length(data.aws_subnets.clients.ids) > 0
      error_message = "No subnet in VPC ${var.vpc} has tag ${var.client_subnets.tag} = ${var.client_subnets.value}, so nothing could reach the cache: correct the environment's caches setting."
    }
  }
}

# One rule per port and range, so a subnet added to the tier is one rule more
# rather than every rule replaced.
resource "aws_vpc_security_group_ingress_rule" "clients" {
  for_each = {
    for pair in setproduct(local.ports, sort([for s in data.aws_subnet.clients : s.cidr_block])) :
    "${pair[0]}-${pair[1]}" => { port = pair[0], cidr = pair[1] }
  }

  security_group_id = aws_security_group.this.id
  ip_protocol       = "tcp"
  from_port         = each.value.port
  to_port           = each.value.port
  cidr_ipv4         = each.value.cidr
  description       = "Valkey from the private tier"
  tags              = local.tags
}

resource "aws_elasticache_user" "this" {
  user_id       = var.name
  user_name     = var.name
  engine        = "valkey"
  access_string = "on ~* &* +@all"
  tags          = local.tags

  authentication_mode {
    type = "iam"
  }
}

resource "aws_elasticache_user_group" "this" {
  user_group_id = var.name
  engine        = "valkey"
  user_ids      = [aws_elasticache_user.this.user_id]
  tags          = local.tags
}

resource "aws_elasticache_serverless_cache" "this" {
  name                 = var.name
  description          = "${var.name}, a cache of ${var.component}"
  engine               = "valkey"
  major_engine_version = var.major_engine_version
  user_group_id        = aws_elasticache_user_group.this.user_group_id
  subnet_ids           = sort(data.aws_subnets.cache.ids)
  security_group_ids   = [aws_security_group.this.id]

  # 0 keeps no snapshots, and the cache's contents go with it.
  snapshot_retention_limit = var.snapshot_retention_days
  daily_snapshot_time      = var.snapshot_retention_days > 0 ? var.daily_snapshot_time : null

  cache_usage_limits {
    data_storage {
      maximum = var.max_data_storage_gb
      unit    = "GB"
    }
    ecpu_per_second {
      maximum = var.max_ecpu_per_second
    }
  }

  tags = local.tags
}
