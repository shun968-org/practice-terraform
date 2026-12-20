output "destination_bucket_name" {
  description = "レプリケーション先(セカンダリリージョン)のバケット名"
  value       = aws_s3_bucket.destination.bucket
}

output "primary_region" {
  description = "プライマリリージョン"
  value       = var.primary_region
}

output "replication_role_arn" {
  description = "S3 レプリケーション用 IAM ロールの ARN"
  value       = aws_iam_role.replication.arn
}

output "secondary_region" {
  description = "セカンダリリージョン"
  value       = var.secondary_region
}

output "source_bucket_name" {
  description = "レプリケーション元(プライマリリージョン)のバケット名"
  value       = aws_s3_bucket.source.bucket
}
