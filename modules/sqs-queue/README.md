# sqs-queue

A message queue for one of your components, in Amazon SQS. Splable runs this
module in your AWS account when a component declares a queue.

It creates the queue and, unless `dead_letter_name` is empty, a dead-letter
queue beside it. A message received `max_receive_count` times without being
deleted moves there, where it can be looked at. The dead-letter queue takes
messages from this queue alone. Both are encrypted with SQS's own key.

## What Splable may change

`SplableWrite`, the IAM policy that says what Splable may change in your
account, lets it create a queue only with a `splable-component` tag, and change
or delete only one that carries it. The module adds the tag to both queues.
Queues you made yourself do not carry it, which keeps them apart, with
[a limit it has](../splable-policies/README.md#what-they-do-not-prevent).
Splable may read the settings of any queue in the account, and never messages.

Your component's pods may send, receive and delete messages.
`SplableBoundary`, the limit on every role Splable makes, allows that only on
queues that carry the tag, and each component's own role names its own queues.

## Inputs

| Name | Default | What it is |
| --- | --- | --- |
| `component` | Required | The component it belongs to, set as its `splable-component` tag |
| `name` | Required | The queue's name |
| `dead_letter_name` | Empty | The dead-letter queue's name. Empty makes none |
| `max_receive_count` | `5` | How many times a message is received before it moves to the dead-letter queue |
| `message_retention_seconds` | `345600` | How long a message is kept, four days by default |
| `dead_letter_retention_seconds` | `1209600` | How long the dead-letter queue keeps one, fourteen days by default |
| `visibility_timeout_seconds` | `30` | How long a received message is hidden from other receivers |
| `tags` | Empty | Tags to add. One the module sets itself keeps the module's value |

## Outputs

| Name | What it is |
| --- | --- |
| `url` | The queue's URL |
| `arn` | Its ARN |
| `name` | Its name |
| `dead_letter_arn` | The dead-letter queue's ARN, or null without one |
| `dead_letter_url` | Its URL, or null without one |

## Tests

They run against a mocked AWS provider, so they need no credentials and create
nothing:

```sh
tofu init -backend=false
tofu test
```
