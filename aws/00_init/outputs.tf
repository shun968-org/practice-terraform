output "bucket_name" {
  description = "作成した S3 バケットの名前"
  value       = aws_s3_bucket.this.bucket
}
