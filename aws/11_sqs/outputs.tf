output "dlq_url" {
  description = "デッドレターキューの URL"
  value       = aws_sqs_queue.dlq.url
}

output "function_name" {
  description = "コンシューマーの Lambda 関数名"
  value       = aws_lambda_function.consumer.function_name
}

output "log_group_name" {
  description = "Lambda のロググループ名"
  value       = aws_cloudwatch_log_group.consumer.name
}

output "queue_url" {
  description = "メインキューの URL"
  value       = aws_sqs_queue.main.url
}
