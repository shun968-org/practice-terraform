# Amazon Q Developer in chat applications(旧 AWS Chatbot)の Slack チャンネル設定。
# Terraform のリソース名や IAM のサービスプリンシパルは、旧称の chatbot のままである。

# チャンネルロール: サービスがこのロールを引き受けて AWS にアクセスする。
data "aws_iam_policy_document" "chatbot_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["chatbot.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "chatbot" {
  name_prefix        = "${local.name_prefix}-chatbot-"
  assume_role_policy = data.aws_iam_policy_document.chatbot_assume_role.json
}

# 通知に必要な最小の権限。アラーム通知にグラフを添えるために CloudWatch を読む。
# コンソールの「Notification permissions」テンプレートと同じ内容である。
data "aws_iam_policy_document" "chatbot" {
  statement {
    actions = [
      "cloudwatch:Describe*",
      "cloudwatch:Get*",
      "cloudwatch:List*",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "chatbot" {
  name   = "notifications-only"
  role   = aws_iam_role.chatbot.id
  policy = data.aws_iam_policy_document.chatbot.json
}

resource "aws_chatbot_slack_channel_configuration" "this" {
  configuration_name = "${local.name_prefix}-alarms"
  iam_role_arn       = aws_iam_role.chatbot.arn
  slack_team_id      = var.slack_team_id
  slack_channel_id   = var.slack_channel_id

  # 購読する SNS トピック。13_budgets のトピックなどを後から足せるようにしている。
  sns_topic_arns = concat(
    [aws_sns_topic.alarms.arn],
    var.additional_sns_topic_arns,
  )

  # ガードレール: チャンネルから実行できる操作の上限を決めるポリシー。
  # 省略すると AdministratorAccess が適用されるため、読み取りだけに絞る。
  guardrail_policy_arns = [
    "arn:aws:iam::aws:policy/CloudWatchReadOnlyAccess",
  ]
}
