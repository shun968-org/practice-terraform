output "bucket_name" {
  description = "サイトのファイルを置いた S3 バケットの名前"
  value       = aws_s3_bucket.site.bucket
}

output "distribution_id" {
  description = "CloudFront ディストリビューションの ID"
  value       = aws_cloudfront_distribution.site.id
}

output "s3_object_url" {
  description = "S3 に直接アクセスする URL(拒否されることの確認用)"
  value       = "https://${aws_s3_bucket.site.bucket_regional_domain_name}/index.html"
}

output "site_url" {
  description = "CloudFront 経由でサイトを開く URL"
  value       = "https://${aws_cloudfront_distribution.site.domain_name}/"
}

output "uploaded_files" {
  description = "アップロードしたファイルと Content-Type の対応"
  value       = { for key, object in aws_s3_object.site : key => object.content_type }
}
