# route53-record

A DNS name for one of your components, pointing at a load balancer you already
have. Splable runs this module in your AWS account when a component's route has
a host of its own.

It creates one alias `A` record. The hosted zone and the load balancer are
found by name, and neither is changed.

- **It never replaces another record.** If something else already holds the
  name, the apply fails.
- **The load balancer may be missing.** `when_missing` says what happens then:
  `fail` refuses the plan, and `recreate` makes no record until the load
  balancer is back.

## What Splable may change

`SplableDnsWrite`, an IAM policy in your account, lets Splable change only `A`
records, and only under the names you list, such as `*.apps.example.com`. List
none and Splable has no access to change DNS.

Route 53 records have no tags, so the policy cannot tell Splable's records from
yours under a name you list. There, it is this module that keeps Splable to its
own records. Give Splable a subdomain you use for nothing else.

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `name` | Required | The record's name in full |
| `zone` | Required | The hosted zone's name |
| `load_balancer` | Required | The load balancer's name |
| `private_zone` | `true` | Whether the zone is private |
| `when_missing` | `fail` | What to do when the load balancer is missing: `fail` or `recreate` |

## Outputs

| Name | What it is |
| --- | --- |
| `fqdn` | The record's name, or null while the load balancer is missing |
| `present` | Whether the load balancer was found |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
