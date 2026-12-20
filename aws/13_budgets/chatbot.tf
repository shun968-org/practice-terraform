# Amazon Q Developer in chat applications(旧 AWS Chatbot)の Slack チャンネル設定。
#
# 同じ AWS アカウントでは、1 つの Slack チャンネルに作れる設定は 1 つだけである。
# 12_alarm_slack が同じチャンネルに設定を作成済みだと、ここでの作成は失敗する。
# その場合は create_slack_channel_configuration を false にして作成を省き、
# このトピックを 12_alarm_slack 側の設定に追加する(README を参照)。

data "aws_iam_policy_document" "chatbot_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["chatbot.amazonaws.com"]
    }
  }
}

# チャンネルロール。予算の通知を流すだけなら AWS の API を呼ぶ必要がないため、
# 権限ポリシーは何も付けない。ロール自体は設定の必須項目である。
resource "aws_iam_role" "chatbot" {
  count = var.create_slack_channel_configuration ? 1 : 0

  name_prefix        = "${local.name_prefix}-chatbot-"
  assume_role_policy = data.aws_iam_policy_document.chatbot_assume_role.json
}

resource "aws_chatbot_slack_channel_configuration" "this" {
  count = var.create_slack_channel_configuration ? 1 : 0

  configuration_name = "${local.name_prefix}-budgets"
  iam_role_arn       = aws_iam_role.chatbot[0].arn
  slack_team_id      = var.slack_team_id
  slack_channel_id   = var.slack_channel_id
  sns_topic_arns     = [aws_sns_topic.budgets.arn]

  # 省略すると AdministratorAccess が適用されるため、読み取りだけに絞る。
  guardrail_policy_arns = [
    "arn:aws:iam::aws:policy/ReadOnlyAccess",
  ]
}
