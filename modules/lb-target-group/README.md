# lb-target-group

The target group a load balancer sends one of your components' requests to.
Splable runs this module in your AWS account when a component has a route.

It creates one target group, with no targets in it. The AWS Load Balancer
Controller in your cluster adds and removes the component's pods, told to by a
`TargetGroupBinding` that Splable puts in the cluster. The two are matched by
the target group's name.

A pod counts as healthy once `health_check_path` answers 200 twice, checked
every 15 seconds. A pod being replaced is given 30 seconds to finish the
requests it has.

## What Splable may change

`SplableWrite`, the IAM policy that says what Splable may change in your
account, lets it create a target group only with a `splable-component` tag,
and change or delete only one that carries it. The module adds the tag. Target
groups you made yourself are out of its reach.

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `component` | Required | The component it serves, set as its `splable-component` tag |
| `name` | Required | The target group's name |
| `vpc` | Required | The `Name` tag of the VPC the load balancer and pods are in |
| `port` | Required | The port the component's containers listen on |
| `health_check_path` | Required | The path the load balancer checks |
| `target_type` | `ip` | `ip` to register pods, or `instance` to register nodes |
| `tags` | Empty | Tags to add. One the module sets itself keeps the module's value |

## Outputs

| Name | What it is |
| --- | --- |
| `arn` | The target group's ARN |
| `name` | Its name |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
