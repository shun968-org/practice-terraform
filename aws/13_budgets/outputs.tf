output "budget_name" {
  description = "作成した予算の名前"
  value       = aws_budgets_budget.monthly.name
}

output "slack_channel_configuration_arn" {
  description = "Slack チャンネル設定の ARN(作らなかった場合は null)"
  value       = one(aws_chatbot_slack_channel_configuration.this[*].chat_configuration_arn)
}

output "sns_topic_arn" {
  description = "予算アラート用 SNS トピックの ARN"
  value       = aws_sns_topic.budgets.arn
}
