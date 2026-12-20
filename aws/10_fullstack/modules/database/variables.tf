variable "deletion_protection_enabled" {
  description = "削除保護を有効にするか。演習では destroy できるよう false にする"
  type        = bool
  default     = false
}

variable "name" {
  description = "クラスターの Name タグに付ける名前"
  type        = string
}
