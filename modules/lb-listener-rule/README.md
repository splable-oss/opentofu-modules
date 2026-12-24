# lb-listener-rule

A route to one of your components, as a rule on a load balancer you already
have. Splable runs this module in your AWS account when a component has a
route.

It creates one listener rule, which matches hosts and paths and forwards to
the component's target group. It does not change the load balancer or its
listener.

- **The load balancer is found by name.** `when_missing` says what happens
  when there is none: `fail` refuses the plan, and `recreate` makes no rule
  until the load balancer is back.
- **Its scheme is checked.** `internal` says whether the load balancer is meant
  to be internal, and the plan fails if AWS says otherwise, so an internal
  route is never put on an internet-facing load balancer.
- **Paths are patterns or regular expressions.** A pattern's `*` matches `/` as
  well, so use `path_regexes` where a match must stay within one segment.

## Weighted canaries

With `weighted` on, the rule forwards to `canary_target_group_arn` as well,
starting with every request going to `target_group_arn`. The module then
leaves the weights alone, for Argo Rollouts to move during a release. Turning
`weighted` on or off replaces the rule, which drops the route for the seconds
in between.

## Load balancers that require a header

A load balancer behind CloudFront can refuse requests that did not come through
your own distribution, by requiring a secret header. Tag the load balancer
`splable:origin-header-parameter` with the name of the SSM parameter that holds
the header's value, and every rule the module makes there matches only requests
whose `x-origin-verify` header has that value. The value is read when the
module plans, and is in the plan and the state, since it is part of the rule.

## What Splable may change

`SplableWrite`, the IAM policy that says what Splable may change in your
account, lets it create a rule only with a `splable-component` tag, and change
or delete only one that carries it. The module adds the tag. Rules you made
yourself are out of its reach.

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `component` | Required | The component it routes to, set as its `splable-component` tag |
| `load_balancer` | Required | The load balancer's name |
| `internal` | Required | Whether the load balancer is meant to be internal |
| `priority` | Required | The rule's priority on the listener. Lower is matched first |
| `hosts` | Required | The hosts it matches |
| `target_group_arn` | Required | The target group it forwards to |
| `port` | `443` | The port of the listener the rule goes on |
| `when_missing` | `fail` | What to do when the load balancer is missing: `fail` or `recreate` |
| `paths` | Empty | Path patterns it matches. Empty matches every path |
| `path_regexes` | Empty | Regular expressions the path matches, in place of `paths` |
| `weighted` | `false` | Whether the rule is a weighted canary's |
| `canary_target_group_arn` | None | The canary's target group, with `weighted` on |
| `tags` | Empty | Tags to add. One the module sets itself keeps the module's value |

## Outputs

| Name | What it is |
| --- | --- |
| `arn` | The rule's ARN, or null while the load balancer is missing |
| `present` | Whether the load balancer was found |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
