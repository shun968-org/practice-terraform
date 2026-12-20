output "bucket_arn" {
  description = "バケットの ARN(バケットポリシーの Resource に使う)"
  value       = aws_s3_bucket.this.arn
}

output "bucket_id" {
  description = "バケットの名前"
  value       = aws_s3_bucket.this.id
}

output "bucket_regional_domain_name" {
  description = "バケットのリージョン別ドメイン名(CloudFront のオリジンに指定する)"
  value       = aws_s3_bucket.this.bucket_regional_domain_name
}
