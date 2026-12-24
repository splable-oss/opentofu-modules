# What the module creates, against a mocked provider: no credentials, and
# nothing is made.

mock_provider "aws" {
  mock_data "aws_vpc" {
    defaults = {
      id = "vpc-0123456789abcdef0"
    }
  }
}

variables {
  component         = "my-component"
  name              = "my-component-web"
  vpc               = "my-vpc"
  port              = 8080
  health_check_path = "/healthz"
}

run "it_is_tagged_with_its_component" {
  command = plan

  assert {
    condition     = aws_lb_target_group.this.tags["splable-component"] == "my-component"
    error_message = "SplableWrite requires the splable-component tag."
  }
}

run "it_is_named_and_placed_as_given" {
  command = plan

  assert {
    condition     = aws_lb_target_group.this.name == "my-component-web" && aws_lb_target_group.this.vpc_id == "vpc-0123456789abcdef0"
    error_message = "The target group should have the name given, in the VPC found."
  }

  assert {
    condition     = aws_lb_target_group.this.port == 8080 && aws_lb_target_group.this.target_type == "ip" && aws_lb_target_group.this.health_check[0].path == "/healthz"
    error_message = "It should send to the port and check the path given."
  }
}

run "a_name_too_long_is_refused" {
  command = plan

  variables {
    name = "my-component-with-a-name-over-32-characters"
  }

  expect_failures = [var.name]
}

run "a_path_without_a_slash_is_refused" {
  command = plan

  variables {
    health_check_path = "healthz"
  }

  expect_failures = [var.health_check_path]
}

run "tags_are_added_to_the_modules_own" {
  command = plan

  variables {
    tags = { "cost-centre" = "1234", Name = "mine" }
  }

  assert {
    condition     = aws_lb_target_group.this.tags["cost-centre"] == "1234" && aws_lb_target_group.this.tags["splable-component"] == "my-component" && aws_lb_target_group.this.tags["Name"] == "my-component-web"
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
