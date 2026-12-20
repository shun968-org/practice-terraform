variable "name_prefix" {
  description = "リソース名の先頭に付ける文字列"
  type        = string
  default     = "practice-terraform-09"
}

variable "region" {
  description = "リソースを作成するリージョン"
  type        = string
  default     = "ap-northeast-1"
}
