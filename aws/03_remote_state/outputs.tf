output "state_bucket_name" {
  description = "state を保存する S3 バケットの名前"
  value       = aws_s3_bucket.state.bucket
}
