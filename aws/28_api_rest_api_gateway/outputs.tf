output "api_base_url" {
  description = "CloudFront 経由の API の URL"
  value       = "https://${aws_cloudfront_distribution.site.domain_name}/api/orders"
}

output "api_gateway_url" {
  description = "API Gateway に直接アクセスする URL(CloudFront を迂回できることの確認用)"
  value       = "${aws_apigatewayv2_api.this.api_endpoint}/api/orders"
}

output "function_names" {
  description = "操作名から Lambda 関数名への対応"
  value       = { for k, f in aws_lambda_function.op : k => f.function_name }
}

output "site_url" {
  description = "CloudFront 経由で画面を開く URL"
  value       = "https://${aws_cloudfront_distribution.site.domain_name}/"
}

output "table_name" {
  description = "注文を保存する DynamoDB テーブルの名前"
  value       = aws_dynamodb_table.orders.name
}
