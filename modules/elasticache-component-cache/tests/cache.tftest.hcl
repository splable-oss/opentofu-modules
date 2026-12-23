# What the module creates, against a mocked provider: no credentials, and
# nothing is made.

mock_provider "aws" {
  mock_data "aws_vpc" {
    defaults = {
      id = "vpc-0123456789abcdef0"
    }
  }

  mock_data "aws_subnet" {
    defaults = {
      cidr_block = "10.0.0.0/20"
    }
  }

  mock_resource "aws_elasticache_serverless_cache" {
    defaults = {
      endpoint        = [{ address = "my-component-sessions.example.com", port = 6379 }]
      reader_endpoint = [{ address = "my-component-sessions.example.com", port = 6380 }]
    }
  }
}

override_data {
  target = data.aws_subnets.cache
  values = {
    ids = ["subnet-b", "subnet-a"]
  }
}

override_data {
  target = data.aws_subnets.clients
  values = {
    ids = ["subnet-c"]
  }
}

variables {
  component = "my-component"
  name      = "my-component-sessions"
  vpc       = "my-vpc"
}

run "everything_is_tagged_with_its_component" {
  command = plan

  assert {
    condition = alltrue([
      for tags in concat([
        aws_elasticache_serverless_cache.this.tags,
        aws_elasticache_user.this.tags,
        aws_elasticache_user_group.this.tags,
        aws_security_group.this.tags,
      ], [for r in aws_vpc_security_group_ingress_rule.clients : r.tags]) :
      tags["splable-component"] == "my-component"
    ])
    error_message = "SplableCacheWrite requires the splable-component tag on each."
  }
}

run "it_admits_the_client_subnets_alone" {
  command = plan

  assert {
    condition     = toset(keys(aws_vpc_security_group_ingress_rule.clients)) == toset(["6379-10.0.0.0/20", "6380-10.0.0.0/20"])
    error_message = "It should admit Valkey's two ports, from the client subnets' ranges."
  }
}

run "its_user_has_no_password" {
  command = plan

  assert {
    condition     = aws_elasticache_user.this.authentication_mode[0].type == "iam"
    error_message = "The user should sign in with IAM."
  }

  assert {
    condition     = aws_elasticache_user.this.user_id == aws_elasticache_user.this.user_name
    error_message = "IAM auth needs a user's name and id to be the same."
  }
}

run "it_is_placed_and_limited" {
  command = plan

  assert {
    condition     = toset(aws_elasticache_serverless_cache.this.subnet_ids) == toset(["subnet-a", "subnet-b"])
    error_message = "The cache should be in the cache subnets."
  }

  assert {
    condition = (
      aws_elasticache_serverless_cache.this.cache_usage_limits[0].data_storage[0].maximum == 1 &&
      aws_elasticache_serverless_cache.this.cache_usage_limits[0].ecpu_per_second[0].maximum == 5000
    )
    error_message = "Its storage and use should be limited by default."
  }
}

run "no_subnet_for_the_cache_fails" {
  command = plan

  override_data {
    target = data.aws_subnets.cache
    values = {
      ids = []
    }
  }

  expect_failures = [aws_security_group.this]
}

run "no_subnet_for_clients_fails" {
  command = plan

  override_data {
    target = data.aws_subnets.clients
    values = {
      ids = []
    }
  }

  expect_failures = [aws_security_group.this]
}

run "tags_are_added_to_the_modules_own" {
  command = plan

  variables {
    tags = { "cost-centre" = "1234", Name = "mine" }
  }

  assert {
    condition     = alltrue([for t in [aws_security_group.this.tags, aws_elasticache_user.this.tags, aws_elasticache_user_group.this.tags, aws_elasticache_serverless_cache.this.tags] : t["cost-centre"] == "1234" && t["splable-component"] == "my-component" && t["Name"] == "my-component-sessions"])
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
