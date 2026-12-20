output "bucket_name" {
  description = "サイトのファイルを置いた S3 バケットの名前"
  value       = aws_s3_bucket.site.bucket
}

output "certificate_arn" {
  description = "発行した ACM 証明書の ARN(us-east-1)"
  value       = aws_acm_certificate.site.arn
}

output "cloudfront_domain_name" {
  description = "ディストリビューションに割り当てられた cloudfront.net のドメイン名"
  value       = aws_cloudfront_distribution.site.domain_name
}

output "distribution_id" {
  description = "CloudFront ディストリビューションの ID"
  value       = aws_cloudfront_distribution.site.id
}

output "site_url" {
  description = "独自ドメインでのサイトの URL"
  value       = "https://${var.domain_name}"
}

output "validation_records" {
  description = "DNS 検証用に作った CNAME レコードの名前と値"
  value = {
    for record in aws_route53_record.validation :
    record.fqdn => one(record.records)
  }
}
