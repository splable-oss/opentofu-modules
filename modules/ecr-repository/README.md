# ecr-repository

An image repository for one of your components, in Amazon ECR. Splable runs
this module in the AWS account that holds your images, when a component builds
an image of its own.

It creates one repository, its lifecycle policy, and its repository policy
where one is given:

- **Tags are fixed once pushed**, so a released tag always names the same
  image. `main` is the one tag that moves, unless `mutable_tags` says
  otherwise.
- **Untagged images expire** after 14 days.
- **Images built from branches go in a repository of their own**, with
  `preview` on, where every image expires after 30 days.
- **Removing a repository that still holds images fails**, unless
  `force_delete` is set.

## What Splable may change

`SplableRegistryWrite`, the IAM policy that says what Splable may change in
the account that holds your images, lets it create a repository only with a
`splable-component` tag, and change or delete only one that carries it.
Repositories you made yourself do not carry it, which keeps them apart, with
[a limit it has](../splable-policies/README.md#what-they-do-not-prevent).
Splable passes the tag in `tags`: the module does not add it.

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `name` | Required | What the repository holds, usually the component's name |
| `preview` | `false` | Whether it holds images built from branches |
| `preview_prefix` | `preview/` | What the name begins with when `preview` is on |
| `mutable_tags` | `["main"]` | Tag patterns that may be moved to another image |
| `untagged_expiry_days` | `14` | Days before an untagged image expires |
| `preview_expiry_days` | `30` | Days before any image expires when `preview` is on |
| `policy` | None | The repository policy as JSON: who may push and pull |
| `force_delete` | `false` | Whether the repository may be deleted with its images |
| `tags` | Empty | Tags on the repository |

## Outputs

| Name | What it is |
| --- | --- |
| `name` | The repository's name, with its prefix |
| `arn` | Its ARN |
| `url` | The URL images are pushed to and pulled from |
| `registry_id` | The ID of the account it is in |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
