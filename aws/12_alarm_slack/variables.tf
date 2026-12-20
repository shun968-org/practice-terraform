variable "additional_sns_topic_arns" {
  description = "Slack チャンネル設定に追加で紐付ける SNS トピックの ARN(13_budgets 用)"
  type        = list(string)
  default     = []
}

variable "alb_arn_suffix" {
  description = "5xx を監視する ALB の ARN サフィックス(app/名前/ID)。null なら作らない"
  type        = string
  default     = null
}

variable "slack_channel_id" {
  description = "通知先の Slack チャンネル ID(例: C07EZ1ABC23)"
  type        = string
}

variable "slack_team_id" {
  description = "認可済みの Slack ワークスペース ID(例: T07EA123LEP)"
  type        = string
}
