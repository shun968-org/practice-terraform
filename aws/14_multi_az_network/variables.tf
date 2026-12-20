variable "az_count" {
  description = "使う AZ の数。2 が最小のマルチ AZ 構成で、3 にすると 1 AZ を失ったときの余力が増える"
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count には 2 か 3 を指定する。"
  }
}

variable "nat_gateway_mode" {
  description = "NAT Gateway の置き方。single は 1 台を全 AZ で共有し、per_az は AZ ごとに 1 台ずつ置く"
  type        = string
  default     = "single"

  validation {
    condition     = contains(["single", "per_az"], var.nat_gateway_mode)
    error_message = "nat_gateway_mode には single か per_az を指定する。"
  }
}

variable "vpc_cidr" {
  description = "VPC の CIDR ブロック。/16 を想定し、ここから /20 のサブネットを切り出す"
  type        = string
  default     = "10.14.0.0/16"
}
