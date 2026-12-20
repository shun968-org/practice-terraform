output "bucket_name" {
  description = "作成した S3 バケットの名前"
  value       = aws_s3_bucket.this.bucket
}

output "lifecycle_rule_ids" {
  description = "設定したライフサイクルルールの ID 一覧"
  value       = aws_s3_bucket_lifecycle_configuration.this.rule[*].id
}
