variable "alb_dns_name" {
  description = "API のオリジンにする ALB の DNS 名"
  type        = string
}

variable "api_path_pattern" {
  description = "ALB に流すパスのパターン"
  type        = string
  default     = "/api/*"
}

variable "name" {
  description = "ディストリビューションのコメントと OAC の名前に使う文字列"
  type        = string
}

variable "price_class" {
  description = "使用するエッジロケーションの範囲。日本のエッジは PriceClass_200 以上に含まれる"
  type        = string
  default     = "PriceClass_200"
}

variable "s3_bucket_regional_domain_name" {
  description = "静的サイトのオリジンにする S3 バケットのリージョン別ドメイン名"
  type        = string
}
