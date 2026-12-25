# elasticache-component-cache

A Valkey cache for one of your components, on ElastiCache Serverless. Splable
runs this module in your AWS account when a component declares a cache.

It creates the cache, a user and user group for it, and a security group with
its rules. The cache takes connections over TLS alone, and only from the
subnets `client_subnets` names.

## Connecting

There is no password. A pod connects to `address` on `port` as `user`, with an
IAM auth token in place of one: a SigV4-signed
`GET http://<name>/?Action=connect&User=<user>&ResourceType=ServerlessCache`
for the service `elasticache`, valid for 15 minutes. Valkey drops a connection
made this way after 12 hours, so a client signs a new token whenever it
connects.

## What it costs

ElastiCache Serverless bills for at least 100 MB of Valkey storage every hour,
whether or not anything uses it. That is a few dollars a month for each cache.
`max_data_storage_gb` and `max_ecpu_per_second` limit the rest.

## What Splable may change

`SplableCacheWrite`, the IAM policy that says what Splable may change about
caches, lets it create a cache, user, user group or security group only with a
`splable-component` tag, and change or delete only one that carries it. The
module adds the tag to each. Those you made yourself do not carry it, which
keeps them apart, with
[a limit it has](../splable-policies/README.md#what-they-do-not-prevent).

`SplableBoundary`, the limit on every role Splable makes, lets pods connect
only to caches that carry the tag, and each component's own role names its own.

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `component` | Required | The component it belongs to, set as its `splable-component` tag |
| `name` | Required | The name of the cache, its user and its user group |
| `vpc` | Required | The `Name` tag of the VPC the cache goes in |
| `subnets` | `{ tag = "Name", value = "Secure*" }` | The tag and value, or pattern, of the subnets the cache goes in |
| `client_subnets` | `{ tag = "kubernetes.io/role/internal-elb", value = "1" }` | The tag and value, or pattern, of the subnets it takes connections from |
| `major_engine_version` | `8` | Valkey's major version, 7 or later |
| `max_data_storage_gb` | `1` | The most it may hold, in GB |
| `max_ecpu_per_second` | `5000` | The most processing units it may use a second |
| `snapshot_retention_days` | `0` | Days a daily snapshot is kept. 0 takes none |
| `daily_snapshot_time` | `17:00` | When the daily snapshot starts, in UTC |
| `tags` | Empty | Tags to add. One the module sets itself keeps the module's value |

## Outputs

| Name | What it is |
| --- | --- |
| `name` | The cache's name |
| `arn` | Its ARN |
| `address` | The address pods connect to |
| `port` | The port for reads and writes |
| `reader_port` | The port for reads that may be slightly behind |
| `user` | The user pods connect as |
| `user_arn` | The user's ARN |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
