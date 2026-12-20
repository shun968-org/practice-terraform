variable "budget_limit_usd" {
  description = "月次のコスト予算の上限(USD)"
  type        = number
  default     = 10

  validation {
    condition     = var.budget_limit_usd > 0
    error_message = "budget_limit_usd には 0 より大きい値を指定する。"
  }
}

variable "create_slack_channel_configuration" {
  description = "Slack チャンネル設定を作るか。12_alarm_slack の設定を使うなら false"
  type        = bool
  default     = true
}

variable "slack_channel_id" {
  description = "通知先の Slack チャンネル ID(例: C07EZ1ABC23)。設定を作る場合は必須"
  type        = string
  default     = null

  # 別の変数を参照する validation で「条件付きの必須」を表す。
  validation {
    condition = (
      !var.create_slack_channel_configuration || var.slack_channel_id != null
    )
    error_message = "Slack チャンネル設定を作る場合は slack_channel_id を指定する。"
  }
}

variable "slack_team_id" {
  description = "認可済みの Slack ワークスペース ID(例: T07EA123LEP)。設定を作る場合は必須"
  type        = string
  default     = null

  validation {
    condition = (
      !var.create_slack_channel_configuration || var.slack_team_id != null
    )
    error_message = "Slack チャンネル設定を作る場合は slack_team_id を指定する。"
  }
}
