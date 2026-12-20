output "cloudfront_domain_name" {
  description = "CloudFront ディストリビューションのドメイン名"
  value       = aws_cloudfront_distribution.site.domain_name
}

output "managed_rules_mode" {
  description = "マネージドルールの現在の動作(count または block)"
  value       = var.managed_rules_enforce ? "block" : "count"
}

output "site_url" {
  description = "サイトの URL。確認の curl に使う"
  value       = "https://${aws_cloudfront_distribution.site.domain_name}/"
}

output "waf_log_group_name" {
  description = "WAF ログの出力先ロググループ名(us-east-1)。ログを無効にした場合は null"
  value       = one(aws_cloudwatch_log_group.waf[*].name)
}

output "web_acl_arn" {
  description = "Web ACL の ARN"
  value       = aws_wafv2_web_acl.site.arn
}

output "web_acl_name" {
  description = "Web ACL の名前"
  value       = aws_wafv2_web_acl.site.name
}
