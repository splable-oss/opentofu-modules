# What Splable may change in Route 53: A records under the names in dns_names,
# made with route53-record.
#
# **Scoped by name, not by tag.** Route 53 has no tags on records, so nothing
# in a policy can tell a record Splable made from one you did. The list is what
# keeps the rest of your zones out of reach. Inside it route53-record is what
# keeps Splable to its own records, by never overwriting one, so a name you use
# for something else does not belong under it.
resource "aws_iam_policy" "dns_write" {
  count = local.dns_write

  name        = "SplableDnsWrite"
  description = "What Splable may change in Route 53: A records under the names the tenant lists, made from its components' intents. Attached only where the tenant allows Splable to write."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "WriteAliasRecords"
        Effect   = "Allow"
        Action   = "route53:ChangeResourceRecordSets"
        Resource = "arn:aws:route53:::hostedzone/*"
        Condition = merge(local.writing, {
          "ForAllValues:StringEquals" = { "route53:ChangeResourceRecordSetsRecordTypes" = ["A"] }
          "ForAllValues:StringLike"   = { "route53:ChangeResourceRecordSetsNormalizedRecordNames" = var.dns_names }

          # ForAllValues is true of a request that carries no value at all, so
          # each key has to be there.
          Null = {
            "route53:ChangeResourceRecordSetsRecordTypes"           = "false"
            "route53:ChangeResourceRecordSetsNormalizedRecordNames" = "false"
          }
        })
      },
    ]
  })
}
