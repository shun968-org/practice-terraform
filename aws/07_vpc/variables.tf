variable "az_count" {
  description = "パブリックサブネットを作る AZ の数"
  type        = number
  default     = 2
}

variable "vpc_cidr" {
  description = "VPC の CIDR ブロック(/16 を想定する)"
  type        = string
  default     = "10.0.0.0/16"
}
