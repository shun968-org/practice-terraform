variable "abort_multipart_days" {
  description = "未完了のマルチパートアップロードを中止するまでの日数"
  type        = number
  default     = 7
}

variable "log_expiration_days" {
  description = "logs/ 配下のオブジェクトを削除するまでの日数"
  type        = number
  default     = 365
}

variable "log_glacier_days" {
  description = "logs/ 配下のオブジェクトを GLACIER_IR に移行するまでの日数"
  type        = number
  default     = 90
}

variable "log_ia_days" {
  description = "logs/ 配下のオブジェクトを STANDARD_IA に移行するまでの日数"
  type        = number
  default     = 30
}

variable "noncurrent_expiration_days" {
  description = "旧バージョンになってから削除するまでの日数"
  type        = number
  default     = 30
}
