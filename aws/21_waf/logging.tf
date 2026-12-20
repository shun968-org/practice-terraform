# WAF のログを CloudWatch Logs に出力する。var.enable_logging が false なら何も作らない。
# ロググループは Web ACL と同じリージョンに置く必要があるため、us-east-1 に作る。

resource "aws_cloudwatch_log_group" "waf" {
  count    = var.enable_logging ? 1 : 0
  provider = aws.us_east_1

  # WAF のログ出力先は、名前が aws-waf-logs- で始まっている必要がある。
  name              = "aws-waf-logs-${local.name}"
  retention_in_days = 1
}

data "aws_caller_identity" "current" {}

# ログ配信サービスがこのロググループに書き込めるようにするリソースポリシー。
# リージョンごとの設定のため、ロググループと同じ us-east-1 に作る。
data "aws_iam_policy_document" "waf_logs" {
  count = var.enable_logging ? 1 : 0

  statement {
    sid       = "AllowWafLogDelivery"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.waf[0].arn}:*"]

    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "arn:aws:logs:us-east-1:${data.aws_caller_identity.current.account_id}:*",
      ]
    }
  }
}

resource "aws_cloudwatch_log_resource_policy" "waf" {
  count    = var.enable_logging ? 1 : 0
  provider = aws.us_east_1

  policy_name     = "${local.name}-waf-logs"
  policy_document = data.aws_iam_policy_document.waf_logs[0].json
}

# Web ACL とロググループを結び付ける。
resource "aws_wafv2_web_acl_logging_configuration" "site" {
  count    = var.enable_logging ? 1 : 0
  provider = aws.us_east_1

  resource_arn            = aws_wafv2_web_acl.site.arn
  log_destination_configs = [aws_cloudwatch_log_group.waf[0].arn]

  # 書き込み許可ができてからログ出力を有効にする。
  depends_on = [aws_cloudwatch_log_resource_policy.waf]
}
