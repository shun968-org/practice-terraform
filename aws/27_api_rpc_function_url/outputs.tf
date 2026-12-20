output "api_base_url" {
  description = "CloudFront 経由の API の URL(末尾に list などの操作名を付ける)"
  value       = "https://${aws_cloudfront_distribution.site.domain_name}/api/orders"
}

output "function_names" {
  description = "操作名から Lambda 関数名への対応"
  value       = { for k, f in aws_lambda_function.op : k => f.function_name }
}

output "function_urls" {
  description = "操作名から関数 URL への対応(直接アクセスが拒否されることの確認用)"
  value       = { for k, u in aws_lambda_function_url.op : k => u.function_url }
}

output "site_url" {
  description = "CloudFront 経由で画面を開く URL"
  value       = "https://${aws_cloudfront_distribution.site.domain_name}/"
}

output "table_name" {
  description = "注文を保存する DynamoDB テーブルの名前"
  value       = aws_dynamodb_table.orders.name
}
