variable "application_log_level" {
  description = "Lambda が CloudWatch Logs に送るアプリケーションログの最低レベル"
  type        = string
  default     = "INFO"

  validation {
    condition = contains(
      ["TRACE", "DEBUG", "INFO", "WARN", "ERROR", "FATAL"],
      var.application_log_level
    )
    error_message = "TRACE / DEBUG / INFO / WARN / ERROR / FATAL のいずれかを指定する。"
  }
}

variable "create_instance" {
  description = "EC2 インスタンスを作るかどうか。false にすると時間課金のリソースがなくなる"
  type        = bool
  default     = true
}

variable "heartbeat_interval_seconds" {
  description = "EC2 上のアプリが INFO ログを 1 行書き込む間隔(秒)"
  type        = number
  default     = 30
}

variable "instance_type" {
  description = "EC2 のインスタンスタイプ。AMI が arm64 のため Graviton 系を指定する"
  type        = string
  default     = "t4g.micro"
}

variable "log_retention_in_days" {
  description = "ロググループの保持期間(日)。CloudWatch Logs が受け付ける値だけを指定できる"
  type        = number
  default     = 7
}

variable "system_log_level" {
  description = "Lambda が CloudWatch Logs に送るシステムログ(START や REPORT)の最低レベル"
  type        = string
  default     = "INFO"

  validation {
    condition     = contains(["DEBUG", "INFO", "WARN"], var.system_log_level)
    error_message = "DEBUG / INFO / WARN のいずれかを指定する。"
  }
}
