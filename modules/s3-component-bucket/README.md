# s3-component-bucket

An S3 bucket for one of your components. Splable runs this module in your AWS
account when a component declares a bucket.

The bucket is private, refuses any request not made over TLS, and is encrypted
with S3's own key. It keeps earlier versions of an object for 30 days, moves
objects to Intelligent-Tiering, and clears uploads abandoned for 7 days.

Its name is `name`, then the region, then the account's alias, such as
`acme-my-component-uploads-us-east-1-acme-dev`. The account must have an alias.

## What Splable may change

Everything Splable may do to a bucket is limited to names that begin with the
prefix chosen for your account, `acme-` above. Two IAM policies say so:
`SplableBucketWrite`, for what Splable changes, and `SplableBoundary`, for what
your components' pods use. Buckets under any other name are out of reach.

Within the prefix, Splable may change a bucket's settings, and list and delete
its objects, which it does only for a bucket with `force_destroy` set. It may
not read what is in them.

## Removing a bucket that holds objects

It fails, unless `force_destroy` is set, and the objects stay. By then the
bucket's policy, public access block, versioning and lifecycle rules are gone,
because they are removed first. Declaring the bucket again puts them back.
Emptying it, or setting `force_destroy`, lets the removal finish.

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `component` | Required | The component it belongs to, set as its `splable-component` tag |
| `name` | Required | The bucket's name, before its region and account alias |
| `force_destroy` | `false` | Whether the bucket may be destroyed with its objects |
| `versioning` | `true` | Whether to keep earlier versions of an object |
| `noncurrent_expiration_days` | `30` | Days an earlier version is kept. 0 keeps them all |
| `expiration_days` | `0` | Days an object is kept. 0 keeps it until it is deleted |
| `intelligent_tiering` | `true` | Whether to move objects to Intelligent-Tiering |
| `tags` | Empty | Tags to add. One the module sets itself keeps the module's value |

## Outputs

| Name | What it is |
| --- | --- |
| `name` | The bucket's full name |
| `arn` | Its ARN |
| `regional_domain_name` | Its regional domain name |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
