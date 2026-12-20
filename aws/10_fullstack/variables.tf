variable "name_prefix" {
  description = "リソース名の先頭に付ける文字列"
  type        = string
  default     = "practice-terraform-10"
}

variable "region" {
  description = "リソースを作成するリージョン"
  type        = string
  default     = "ap-northeast-1"
}

variable "vpc_cidr" {
  description = "ALB を置く VPC の CIDR ブロック"
  type        = string
  default     = "10.10.0.0/16"
}
