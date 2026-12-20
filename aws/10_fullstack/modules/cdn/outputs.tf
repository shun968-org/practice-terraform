output "distribution_arn" {
  description = "ディストリビューションの ARN(バケットポリシーの条件に使う)"
  value       = aws_cloudfront_distribution.this.arn
}

output "distribution_id" {
  description = "ディストリビューションの ID(キャッシュ削除に使う)"
  value       = aws_cloudfront_distribution.this.id
}

output "domain_name" {
  description = "ディストリビューションのドメイン名(*.cloudfront.net)"
  value       = aws_cloudfront_distribution.this.domain_name
}
