output "bucket_arn" {
  description = "作成した S3 バケットの ARN"
  value       = aws_s3_bucket.this.arn
}

output "bucket_name" {
  description = "作成した S3 バケットの名前"
  value       = aws_s3_bucket.this.bucket
}

output "bucket_tags" {
  description = "バケットに付いたタグ(default_tags を含む)"
  value       = aws_s3_bucket.this.tags_all
}
