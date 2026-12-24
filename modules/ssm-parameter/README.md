# ssm-parameter

A configuration value for one of your components, as a parameter in AWS
Systems Manager Parameter Store. Splable runs this module in your AWS account
when a component declares a parameter.

It creates one `aws_ssm_parameter` and nothing else, of one of two kinds:

| `value` | Creates | Who sets the value |
| --- | --- | --- |
| Given | A `String` | Splable, from the component's intent |
| Empty | A `SecureString` holding a placeholder | You, once it exists |

A `String` is plain text: its value is in the intent, the plan and the
Terraform state, so it is for configuration and never for a secret.

The module writes a `SecureString`'s placeholder once, when it creates the
parameter, and never writes the value again. The value is stored in neither
the plan nor the state. Planning does read the parameter back from AWS, so
the role Splable uses is allowed to read parameters under `/splable/`. Set
the value with:

```sh
aws ssm put-parameter --overwrite --type SecureString \
  --name /splable/my-component/api-key --value file://api-key.txt
```

## Where it writes

Every path starts with `/splable/`, so everything Splable wrote is in one
place in Parameter Store. That is also all it may write: `SplableWrite`, the
IAM policy that says what Splable may change in your account, allows it to
write parameters under `/splable/` alone. The module refuses any other path
when it plans, before anything is changed.

## Inputs

| Name | Required | What it is |
| --- | --- | --- |
| `component` | Yes | The component the value belongs to, used in the description |
| `name` | Yes | What the value is, used in the description |
| `path` | Yes | The parameter's full path, under `/splable/` |
| `value` | No | The value of a `String`. Empty makes a `SecureString` |
| `description` | No | The description Parameter Store shows. Empty names the component |
| `tags` | No | Tags to add to it |

## Outputs

| Name | What it is |
| --- | --- |
| `name` | The parameter's full path |
| `arn` | Its ARN |
| `version` | Its version, which goes up each time its value changes |
| `secure` | Whether it is a `SecureString` |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
