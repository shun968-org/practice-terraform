variable "alarm_period" {
  description = "しきい値レベル以上のログ件数を集計する期間(秒)。60 の倍数で指定する"
  type        = number
  default     = 60

  validation {
    condition     = var.alarm_period >= 60 && var.alarm_period % 60 == 0
    error_message = "alarm_period は 60 以上の 60 の倍数で指定する。"
  }
}

variable "alarm_threshold" {
  description = "1 期間にこの件数以上のログ(しきい値レベル以上)が出たら ALARM にする"
  type        = number
  default     = 3

  validation {
    condition     = var.alarm_threshold >= 1
    error_message = "alarm_threshold は 1 以上で指定する。"
  }
}

variable "enable_log_forwarding" {
  description = "サブスクリプションフィルターでログ本文を通知する経路(方式 2)を有効にするか"
  type        = bool
  default     = true
}

variable "log_retention_in_days" {
  description = "ロググループの保持期間(日)"
  type        = number
  default     = 7
}

variable "min_level" {
  description = "検出するログレベルの下限。このレベル以上のログを検出する"
  type        = string
  default     = "ERROR"

  # validation から locals を参照できるのは Terraform 1.9 以降である。
  # レベルの一覧を locals の 1 か所だけで管理するために参照している。
  validation {
    condition     = contains(local.log_levels, var.min_level)
    error_message = "min_level は DEBUG / INFO / WARNING / ERROR / CRITICAL のいずれかを大文字で指定する。"
  }
}

variable "notification_email" {
  description = "通知を受け取るメールアドレス。null ならサブスクリプションを作らない"
  type        = string
  default     = null
}
