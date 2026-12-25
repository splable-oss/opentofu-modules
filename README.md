# opentofu-modules

The OpenTofu modules [Splable](https://splable.com) runs in its customers' AWS
accounts. Splable deploys the components in your repositories to your own
clusters. When a component needs something in AWS, such as a queue or a
bucket, Splable makes it with one of these. They are published so you can read
exactly what runs in your account.

| Module | What it makes |
| --- | --- |
| [`ecr-repository`](modules/ecr-repository) | A repository for a component's images |
| [`elasticache-component-cache`](modules/elasticache-component-cache) | A Valkey cache on ElastiCache Serverless |
| [`lb-listener-rule`](modules/lb-listener-rule) | A route on a load balancer you already have |
| [`lb-target-group`](modules/lb-target-group) | The target group a load balancer sends requests to |
| [`route53-record`](modules/route53-record) | A DNS name pointing at a load balancer |
| [`s3-component-bucket`](modules/s3-component-bucket) | A private, encrypted S3 bucket |
| [`service-identity`](modules/service-identity) | The IAM role a component's pods run as |
| [`sqs-queue`](modules/sqs-queue) | An SQS queue and its dead-letter queue |
| [`ssm-parameter`](modules/ssm-parameter) | A configuration value in Parameter Store |

Each module's README lists its inputs and outputs, and what Splable may change.

## What limits Splable in your account

The modules above say what Splable makes. IAM policies in your account say what
it is able to make, whatever a module asks for. They are a module too,
[`splable-policies`](modules/splable-policies), which you apply and Splable
does not:

- **`SplableWrite`** covers roles, Pod Identity associations, parameters,
  target groups, listener rules and queues. **`SplableBucketWrite`**,
  **`SplableCacheWrite`**, **`SplableDnsWrite`** and
  **`SplableRegistryWrite`** cover what their names say.
- **`SplableBoundary`** is the permissions boundary on every role Splable
  makes. It limits what your components' pods can be allowed to do.

The policies keep Splable to what it made in three ways, which is why the
modules use them:

- **A path.** Roles and parameters are under `/splable/`.
- **A tag.** Load balancer resources, queues, caches and image repositories
  carry `splable-component`, naming the component they belong to.
- **A name.** Buckets begin with a prefix chosen for your account, and DNS
  records are under the names you list.

The tag has a limit on queues, caches and image repositories, which the
module's README explains beside
[what else the policies do not prevent](modules/splable-policies/README.md#what-they-do-not-prevent).

## Checking what ran

Splable runs each module in the table above as a package, built from a release
tag here. The package can be built again from the tag alone and always has the
same digest, so you can check that what ran in your account is what you read
here.

Splable records the digest of each package it ran in the component's
`infra.json`, under `packages`. To compare one, clone this repository and run,
with [Go](https://go.dev) installed:

```sh
git fetch --tags
go run ./tools/digest ssm-parameter/v1.3.1
```

Versions from before this repository opened were built from private source, so
they cannot be checked this way.

## Using a module yourself

You can call one from your own configuration, by its tag:

```hcl
module "log_level" {
  source = "git::https://github.com/splable-oss/opentofu-modules.git//modules/ssm-parameter?ref=ssm-parameter/v1.3.1"

  component = "my-component"
  name      = "log-level"
  path      = "/splable/my-component/log-level"
  value     = "info"
}
```

They are written for Splable to call, so they keep its paths, tags and names.
`service-identity` also needs a policy named `SplableBoundary` in the account.
They work with OpenTofu, which Splable uses, and with Terraform.

## Versions

Each module has a version of its own, following
[Semantic Versioning](https://semver.org), and is tagged `<module>/v<version>`.
A release tag is never moved or deleted.

A new major version may replace something in your account, or need a change to
how the module is called. The release says which.

## Issues and pull requests

Questions, problems and ideas are welcome from anybody, as issues. **Pull
requests from outside Splable are not taken**, because this code runs in other
people's AWS accounts. Open an issue instead and say what you would change.

Report a security problem privately, as [SECURITY.md](SECURITY.md) describes.

## Developing

You need [OpenTofu](https://opentofu.org), Go and Docker. Nothing here needs
AWS credentials: the tests mock the provider and create nothing.

```sh
scripts/test.sh                 # format, validate and test every module
scripts/test.sh ssm-parameter   # or the ones you name
scripts/release.sh              # what a merge would release
go test ./...
docker run --rm -v "$PWD:/data:ro" ghcr.io/terraform-linters/tflint:v0.66.0 --recursive --config /data/.tflint.hcl
```

A change to a module's `.tf` files raises its `VERSION` in the same pull
request, and the build fails if it does not. Merging releases every module
whose `VERSION` has no tag yet.

A module may not call another module, or read a file beside it: its package
holds the `.tf` files at its root and nothing else.

Pull requests are squashed and the title becomes the commit, so it follows
[Conventional Commits](https://www.conventionalcommits.org/): `feat:`, `fix:`,
`docs:` and so on, with a `!` for a new major version.

## Licence

MIT - see [LICENSE](LICENSE).
