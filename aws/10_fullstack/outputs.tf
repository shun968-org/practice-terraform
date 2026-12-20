output "alb_dns_name" {
  description = "ALB の DNS 名(CloudFront 以外から届かないことの確認に使う)"
  value       = module.alb.dns_name
}

output "api_url" {
  description = "CloudFront 経由の API の URL"
  value       = "https://${module.cdn.domain_name}/api/visits"
}

output "distribution_id" {
  description = "CloudFront ディストリビューションの ID(キャッシュ削除に使う)"
  value       = module.cdn.distribution_id
}

output "dsql_endpoint" {
  description = "DSQL クラスターのエンドポイント"
  value       = module.database.endpoint
}

output "function_name" {
  description = "API を処理する Lambda 関数の名前"
  value       = module.api_function.function_name
}

output "site_bucket_name" {
  description = "静的サイトのファイルを置いた S3 バケットの名前"
  value       = module.static_site.bucket_id
}

output "site_url" {
  description = "CloudFront 経由のサイトの URL"
  value       = "https://${module.cdn.domain_name}/"
}
