variable "cache_policy_name" {
  description = "キャッシュビヘイビアに使うマネージドキャッシュポリシーの名前。既定ではフェイルオーバーを観察しやすいようキャッシュを無効にする"
  type        = string
  default     = "Managed-CachingDisabled"
}

variable "failover_status_codes" {
  description = "プライマリオリジンがこのステータスコードを返したら、セカンダリオリジンに切り替える"
  type        = set(number)
  default     = [403, 404, 500, 502, 503, 504]
}

variable "primary_region" {
  description = "プライマリオリジンのバケットを置くリージョン"
  type        = string
  default     = "ap-northeast-1"
}

variable "secondary_region" {
  description = "セカンダリオリジンのバケットを置くリージョン"
  type        = string
  default     = "ap-northeast-3"

  validation {
    condition     = var.secondary_region != var.primary_region
    error_message = "secondary_region は primary_region と異なるリージョンにする。"
  }
}

variable "simulate_primary_failure" {
  description = "true にするとプライマリのバケットポリシーを外し、CloudFront からの読み取りを 403 にして障害を再現する"
  type        = bool
  default     = false
}
