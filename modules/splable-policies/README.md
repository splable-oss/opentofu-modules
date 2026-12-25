# splable-policies

The IAM policies that say what Splable may change in your AWS account. These
are what limit Splable, whatever the other modules here ask for.

Splable does not run this module. It is applied by whoever manages the
account, and Splable cannot change the policies it makes. Splable's own
accounts use it too.

| Policy | Made when | What it lets Splable change |
| --- | --- | --- |
| `SplableWrite` | `write` is on | Roles, Pod Identity associations, parameters, target groups, listener rules and queues |
| `SplableCacheWrite` | `write` is on | ElastiCache caches, with their users, security groups and VPC endpoints |
| `SplableBucketWrite` | `write` is on and `bucket_prefix` is set | S3 buckets whose names begin with the prefix |
| `SplableDnsWrite` | `write` is on and `dns_names` lists a name | `A` records in Route 53 under those names |
| `SplableRegistryWrite` | `registry_write` is on | ECR image repositories |
| `SplableBoundary` | `write` is on | Nothing: it limits the roles Splable makes |

With nothing turned on, the module makes nothing.

## Attaching them

The policies do nothing until they are attached to the role Splable assumes in
your account. To stop Splable changing anything, detach them:

```hcl
module "splable_policies" {
  source = "git::https://github.com/splable-oss/opentofu-modules.git//modules/splable-policies?ref=splable-policies/v1.0.0"

  write         = true
  bucket_prefix = "my-company"
  dns_names     = ["*.apps.example.com"]
}

resource "aws_iam_role_policy_attachment" "splable" {
  count = length(module.splable_policies.policy_arns)

  role       = "SplableIntegration"
  policy_arn = module.splable_policies.policy_arns[count.index]
}
```

`SplableBoundary` is not in `policy_arns`. Splable puts it on the roles it
makes, and it does not belong on Splable's own.

**They act only for a session tagged `splable-access=write`.** Your role's
trust policy decides who may set that tag, by allowing them `sts:TagSession`.
Allow it to Splable alone. Anybody else you trust to assume the role can then
read with it and change nothing.

## How Splable is kept to what it made

- **By path.** Roles and parameters are under `/splable/`, and Splable can
  change none outside it.
- **By name.** Buckets begin with `bucket_prefix`, and DNS records are under
  `dns_names`. Splable can change anything there, whoever made it, so keep the
  prefix and the names for Splable alone.
- **By tag.** Target groups, listener rules, queues, caches, their security
  groups and image repositories carry `splable-component`. Splable can make
  one only with the tag, and change or delete only one that has it.

## What they do not prevent

- **Splable could tag a queue, image repository, or ElastiCache cache or user
  you made, and then change or delete it.** AWS does not let a policy tell
  tagging a new one from tagging one that exists. The modules here tag only
  what they make, so the tag guards against mistakes, and not against somebody
  misusing Splable's access. Target groups, listener rules and security groups
  can be tagged only as they are made, so yours stay out of reach.
- **A role Splable makes could trust somebody else.** IAM cannot limit what a
  trust policy says. The `service-identity` module trusts EKS Pod Identity
  alone, and whoever assumes such a role is still held to `SplableBoundary`.
- **`SplableBoundary` is wide for reads.** It allows any parameter and any
  secret in the account to be read and decrypted, and any RDS database to be
  connected to, because components use ones Splable did not make. What each
  component may read is in its own role's policy, which Splable writes.
- **Splable can see more than it can change.** It can find roles, VPCs,
  subnets, security groups, load balancers, DNS records and caches anywhere in
  the account, and read their settings. It can read the settings of any queue,
  and never its messages. The one value it can read outside `/splable/` is the
  header a load balancer behind CloudFront may require, in parameters named
  `/cloudfront-origin/<name>/header`.

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `write` | `false` | Whether Splable may change things where your components run |
| `registry_write` | `false` | Whether it may make and change image repositories |
| `bucket_prefix` | Empty | What every bucket Splable makes begins with, up to 20 characters. Empty allows none |
| `dns_names` | Empty | The names it may make `A` records for, such as `*.apps.example.com`. Empty allows none |

## Outputs

| Name | What it is |
| --- | --- |
| `policy_arns` | The policies to attach to the role Splable assumes |
| `boundary_arn` | `SplableBoundary`'s ARN, or null without `write` |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
