data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# アラームの通知を受け取るトピック。CloudWatch がここに発行し、
# Amazon Q Developer in chat applications が購読して Slack に流す。
resource "aws_sns_topic" "alarms" {
  name = "${local.name_prefix}-alarms"
}

# トピックポリシー: CloudWatch アラームからの発行を許可する。
# サービスプリンシパルへの許可は、条件を付けないと他アカウントのアラームからも
# 発行できてしまう(混乱した代理問題)。発行元を自アカウントのアラームに絞る。
data "aws_iam_policy_document" "alarms_topic" {
  statement {
    sid       = "AllowCloudWatchAlarms"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alarms.arn]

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

resource "aws_sns_topic_policy" "alarms" {
  arn    = aws_sns_topic.alarms.arn
  policy = data.aws_iam_policy_document.alarms_topic.json
}
