output "distribution_domain_name" {
  description = "CloudFront distribution のドメイン名"
  value       = aws_cloudfront_distribution.this.domain_name
}

output "distribution_id" {
  description = "CloudFront distribution の ID"
  value       = aws_cloudfront_distribution.this.id
}

output "primary_bucket_name" {
  description = "プライマリオリジン(プライマリリージョン)のバケット名"
  value       = aws_s3_bucket.primary.bucket
}

output "secondary_bucket_name" {
  description = "セカンダリオリジン(セカンダリリージョン)のバケット名"
  value       = aws_s3_bucket.secondary.bucket
}

output "site_url" {
  description = "ブラウザや curl で開く URL"
  value       = "https://${aws_cloudfront_distribution.this.domain_name}/"
}
