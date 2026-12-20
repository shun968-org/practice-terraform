output "alb_dns_name" {
  description = "ALB の DNS 名"
  value       = aws_lb.this.dns_name
}

output "alb_url" {
  description = "ALB にアクセスする URL(HTTP)"
  value       = "http://${aws_lb.this.dns_name}/"
}

output "bucket_name" {
  description = "Lambda が読み取るオブジェクトを置いた S3 バケットの名前"
  value       = aws_s3_bucket.this.bucket
}

output "function_name" {
  description = "ALB から呼び出される Lambda 関数の名前"
  value       = aws_lambda_function.this.function_name
}

output "log_group_name" {
  description = "Lambda のログが出力されるロググループの名前"
  value       = aws_cloudwatch_log_group.lambda.name
}

output "private_route_table_id" {
  description = "プライベートサブネットのルートテーブルの ID"
  value       = aws_route_table.private.id
}

output "s3_endpoint_id" {
  description = "S3 のゲートウェイ型 VPC エンドポイントの ID(作らない場合は null)"
  value       = one(aws_vpc_endpoint.s3[*].id)
}

output "target_group_arn" {
  description = "Lambda を登録したターゲットグループの ARN"
  value       = aws_lb_target_group.lambda.arn
}
