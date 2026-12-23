# service-identity

The AWS identity one of your components runs as. Splable runs this module in
your AWS account when a component needs to use something in AWS, such as a
queue or a bucket.

It creates an IAM role under `/splable/`, an inline policy holding what the
component may do, and an EKS Pod Identity association that gives the role to
one service account in one namespace. Only EKS Pod Identity may assume the
role.

## What Splable may change

Every role carries `SplableBoundary`, a permissions boundary that limits what
any component can be allowed to do. `SplableWrite`, the IAM policy that says
what Splable may change in your account, lets it create a role only under
`/splable/` and only with that boundary. The module sets both and takes
neither as an input. A permission in `statements` that the boundary does not
allow has no effect.

## Clusters that are destroyed and made again

A cluster takes its associations with it when it is destroyed, and pods need
them back before they start. With `associate` off and `discoverable_in` naming
the clusters, the module makes no association. It tags the role instead, and
whatever creates the cluster reads the tags and makes the association then:

| Tag | Holds |
| --- | --- |
| `splable-pod-identity-clusters` | The clusters' names, separated by spaces |
| `splable-pod-identity-namespace` | The namespace |
| `splable-pod-identity-service-account` | The service account |

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `name` | Required | The role's name |
| `namespace` | Required | The namespace the component's pods run in |
| `service_account` | Required | The service account they run as |
| `statements` | Empty | What the role may do, as `Allow` statements |
| `description` | Empty | The description IAM shows. Empty names the namespace and service account |
| `associate` | `true` | Whether to make the Pod Identity association |
| `cluster_name` | Empty | The cluster the association is made in. Needed while `associate` is on |
| `discoverable_in` | Empty | Clusters to tag the role for instead, with `associate` off |
| `disable_session_tags` | `false` | Whether to turn off the session tags Pod Identity adds |
| `tags` | Empty | Tags to add. One the module sets itself keeps the module's value |

## Outputs

| Name | What it is |
| --- | --- |
| `role_arn` | The role's ARN |
| `role_name` | The role's name |
| `association_id` | The association's ID, or null while `associate` is off |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
