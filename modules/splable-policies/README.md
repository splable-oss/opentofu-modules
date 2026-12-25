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
your account:

```hcl
module "splable_policies" {
  source = "git::https://github.com/splable-oss/opentofu-modules.git//modules/splable-policies?ref=splable-policies/v2.0.0"

  write         = true
  bucket_prefix = "my-company-splable"
  dns_names     = ["*.apps.example.com"]
}

resource "aws_iam_role_policy_attachment" "splable" {
  for_each = module.splable_policies.policy_arns

  role       = "SplableIntegration"
  policy_arn = each.value
}
```

`SplableBoundary` is not in `policy_arns`. Splable puts it on the roles it
makes, and it does not belong on Splable's own.

**They act only for a session tagged `splable-access=write`.** Your role's
trust policy decides who may set that tag, by allowing them `sts:TagSession`.
Allow it to Splable alone. Anybody else you trust to assume the role can then
read with it and change nothing.

**To stop Splable changing anything, detach them**, and leave `write` on.
Turning it off removes `SplableBoundary` too, which every role Splable made
still names, so do that only once no role is left under `/splable/`.

## How Splable is kept to what it made

- **By path.** Roles and parameters are under `/splable/`, and Splable can
  change none outside it.
- **By name.** Buckets begin with `bucket_prefix`, and DNS records are under
  `dns_names`. Splable can change anything there, whoever made it, so choose a
  prefix and names that nothing else in your account uses.
- **By tag.** Target groups, listener rules, queues, caches, their security
  groups and image repositories carry `splable-component`. Splable can make
  one only with the tag, and change or delete only one that has it.

## What they do not prevent

The modules here do none of these things. They are what the policies alone
would allow, if Splable had a fault or somebody misused its access.

- **Reading what `SplableBoundary` allows, through a role.** The boundary
  allows any parameter and any secret in the account to be read and decrypted,
  and any RDS database to be connected to, because components use ones Splable
  did not make. The policies do not give Splable those reads directly. But it
  can make a role that has them, and IAM cannot limit who that role trusts, so
  Splable could make one it can use itself. Treat everything the boundary
  allows as within Splable's reach.
- **Reading objects in Splable's buckets**, by changing the bucket's policy.
- **Taking over a queue, image repository, or ElastiCache cache or user you
  made.** Splable could add its tag to one, and then change or delete it. AWS
  does not let a policy tell tagging a new one from tagging one that exists.
  Target groups, listener rules and security groups can be tagged only as they
  are made, so yours cannot be taken over.
- **Changing or deleting a Pod Identity association you made**, in any EKS
  cluster in the account. The pods using it would lose their AWS access, or be
  given one of Splable's roles in place of yours.
- **Adding a listener rule ahead of yours**, on any Application Load Balancer
  in the account. It could take requests meant for your application, without
  changing your rule.
- **Deleting the VPC endpoint of a serverless cache you made**, which carries
  the same ElastiCache tag as those of Splable's caches.

Splable can also see more than it can change. It can find roles, VPCs, subnets,
security groups, load balancers, DNS records and caches anywhere in the
account, and read their settings, and the settings of any queue. It can read
the header a load balancer behind CloudFront may require, in parameters named
`/cloudfront-origin/<name>/header`.

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `write` | `false` | Whether to make the policies for an account your components run in |
| `registry_write` | `false` | Whether to make the policy for the account that holds your images |
| `bucket_prefix` | Empty | What every bucket Splable makes begins with, up to 20 characters. Empty allows none |
| `dns_names` | Empty | The names it may make `A` records for, such as `*.apps.example.com`. Empty allows none |

## Outputs

| Name | What it is |
| --- | --- |
| `policy_arns` | The policies to attach to the role Splable assumes, as a map from each one's name to its ARN |
| `boundary_arn` | `SplableBoundary`'s ARN, or null without `write` |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
