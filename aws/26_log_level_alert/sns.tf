data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# 通知を受け取るトピック。方式 1 のアラームと方式 2 の通知用 Lambda の
# 両方がここに発行する。
resource "aws_sns_topic" "alerts" {
  name = "${local.name_prefix}-alerts"
}

# トピックポリシー: CloudWatch アラームからの発行を許可する。
# サービスプリンシパルへの許可は、条件を付けないと他アカウントのアラームからも
# 発行できてしまう(混乱した代理問題)。発行元を自アカウントのアラームに絞る。
# 通知用 Lambda は実行ロールの権限(notifier.tf)で発行するため、ここには書かない。
data "aws_iam_policy_document" "alerts_topic" {
  statement {
    sid       = "AllowCloudWatchAlarms"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]

    principals {
      type        = "Service"
      identifiers = ["cloudwatch.amazonaws.com"]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "arn:aws:cloudwatch:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:alarm:*",
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_sns_topic_policy" "alerts" {
  arn    = aws_sns_topic.alerts.arn
  policy = data.aws_iam_policy_document.alerts_topic.json
}

# メールのサブスクリプション。アドレスが渡されたときだけ作る。
# apply の後に確認メールが届く。メール内のリンクで承認するまで通知は届かない。
resource "aws_sns_topic_subscription" "email" {
  count = var.notification_email == null ? 0 : 1

  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.notification_email
}
