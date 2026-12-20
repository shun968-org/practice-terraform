output "alarm_names" {
  description = "作成した CloudWatch アラームの名前"
  value = [
    aws_cloudwatch_metric_alarm.alert_count.alarm_name,
    aws_cloudwatch_metric_alarm.critical.alarm_name,
  ]
}

output "alert_filter_pattern" {
  description = "min_level から組み立てた、しきい値レベル以上を拾うフィルターパターン"
  value       = local.alert_filter_pattern
}

output "alert_levels" {
  description = "検出対象になるログレベルのリスト"
  value       = local.alert_levels
}

output "app_function_name" {
  description = "ログを出すアプリケーションの Lambda 関数の名前"
  value       = aws_lambda_function.app.function_name
}

output "app_log_group_name" {
  description = "アプリケーションのロググループの名前"
  value       = aws_cloudwatch_log_group.app.name
}

output "critical_filter_pattern" {
  description = "最も重いレベルだけを拾うフィルターパターン"
  value       = local.critical_filter_pattern
}

output "metric_namespace" {
  description = "メトリクスフィルターが発行するカスタムメトリクスの名前空間"
  value       = local.metric_namespace
}

output "notifier_log_group_name" {
  description = "通知用の Lambda 関数のロググループの名前"
  value       = aws_cloudwatch_log_group.notifier.name
}

output "sns_topic_arn" {
  description = "通知先の SNS トピックの ARN"
  value       = aws_sns_topic.alerts.arn
}
