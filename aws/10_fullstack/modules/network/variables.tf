variable "az_count" {
  description = "サブネットを作る AZ の数"
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2
    error_message = "ALB は 2 つ以上の AZ を必要とするため、az_count は 2 以上にする。"
  }
}

variable "name" {
  description = "各リソースの Name タグに付ける名前"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC の CIDR ブロック(/16 を想定する)"
  type        = string
}
