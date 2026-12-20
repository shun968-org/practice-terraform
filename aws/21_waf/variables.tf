variable "blocked_cidrs" {
  description = "拒否する送信元の IPv4 CIDR の一覧(例: [\"203.0.113.10/32\"])。空なら誰も拒否しない"
  type        = list(string)
  default     = []
}

variable "enable_logging" {
  description = "WAF のログを CloudWatch Logs(us-east-1)に出力するかどうか"
  type        = bool
  default     = true
}

variable "managed_rules_enforce" {
  description = "マネージドルールで実際にブロックするかどうか。false なら Count(数えるだけ)にする"
  type        = bool
  default     = false
}

variable "rate_limit" {
  description = "レートベースルールの上限。集計期間内に 1 つの IP から受け付けるリクエスト数"
  type        = number
  default     = 100

  validation {
    condition     = var.rate_limit >= 10
    error_message = "rate_limit は 10 以上を指定する。"
  }
}

variable "rate_limit_window_sec" {
  description = "レートベースルールの集計期間(秒)。60、120、300、600 のいずれか"
  type        = number
  default     = 60

  validation {
    condition     = contains([60, 120, 300, 600], var.rate_limit_window_sec)
    error_message = "rate_limit_window_sec は 60、120、300、600 のいずれかを指定する。"
  }
}
