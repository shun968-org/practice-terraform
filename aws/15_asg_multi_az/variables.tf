variable "allowed_cidr" {
  description = "ALB への HTTP アクセスを許可する送信元 CIDR。自分の IP だけに絞る場合は x.x.x.x/32 を指定する"
  type        = string
  default     = "0.0.0.0/0"
}

variable "az_count" {
  description = "使う AZ の数。2 が最小のマルチ AZ 構成で、3 にすると 1 AZ を失ったときの余力が増える"
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count には 2 か 3 を指定する。"
  }
}

variable "instance_count" {
  description = "Auto Scaling Group が維持するインスタンス数。az_count 以上にすると全 AZ に行き渡る"
  type        = number
  default     = 2

  validation {
    condition     = var.instance_count >= 1 && var.instance_count <= 6
    error_message = "instance_count には 1 から 6 の値を指定する。"
  }
}

variable "instance_type" {
  description = "EC2 のインスタンスタイプ。AMI が arm64 用のため Graviton 系(t4g など)を指定する"
  type        = string
  default     = "t4g.micro"
}

variable "vpc_cidr" {
  description = "VPC の CIDR ブロック。/16 を想定し、ここから /24 のサブネットを切り出す"
  type        = string
  default     = "10.15.0.0/16"
}
