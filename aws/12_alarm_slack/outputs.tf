output "alarm_names" {
  description = "作成した CloudWatch アラームの名前"
  value = concat(
    [
      aws_cloudwatch_metric_alarm.dlq_backlog.alarm_name,
      aws_cloudwatch_metric_alarm.lambda_errors.alarm_name,
    ],
    aws_cloudwatch_metric_alarm.alb_5xx[*].alarm_name,
  )
}

output "dlq_url" {
  description = "デッドレターキューの URL"
  value       = aws_sqs_queue.dlq.url
}

output "function_name" {
  description = "コンシューマーの Lambda 関数名"
  value       = aws_lambda_function.consumer.function_name
}

output "queue_url" {
  description = "メインキューの URL"
  value       = aws_sqs_queue.main.url
}

output "slack_channel_configuration_arn" {
  description = "Slack チャンネル設定の ARN"
  value       = aws_chatbot_slack_channel_configuration.this.chat_configuration_arn
}

output "sns_topic_arn" {
  description = "アラーム通知用 SNS トピックの ARN"
  value       = aws_sns_topic.alarms.arn
}
