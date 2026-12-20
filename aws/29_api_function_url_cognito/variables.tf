variable "log_retention_in_days" {
  description = "Lambda のロググループにログを保持する日数"
  type        = number
  default     = 7
}

variable "waf_rate_limit" {
  description = "同じ送信元 IP アドレスから 5 分間に受け付けるリクエスト数の上限"
  type        = number
  default     = 100

  validation {
    condition     = var.waf_rate_limit >= 10
    error_message = "WAF のレートベースルールの上限は 10 以上にする。"
  }
}
