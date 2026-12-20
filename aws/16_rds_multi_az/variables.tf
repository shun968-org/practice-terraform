variable "az_count" {
  description = "使う AZ の数。2 が最小のマルチ AZ 構成で、DB サブネットグループには 2 つ以上の AZ が必要である"
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count には 2 か 3 を指定する。"
  }
}

variable "create_bastion" {
  description = "DB に接続して確認するための踏み台 EC2(Session Manager で入る)を作るかどうか"
  type        = bool
  default     = false
}

variable "engine_version" {
  description = "PostgreSQL のバージョン。メジャーバージョンだけを指定し、マイナーバージョンは RDS に任せる"
  type        = string
  default     = "17"
}

variable "instance_class" {
  description = "DB インスタンスクラス"
  type        = string
  default     = "db.t4g.micro"
}

variable "multi_az" {
  description = "マルチ AZ 配置にするかどうか。false にするとスタンバイのないシングル AZ になる"
  type        = bool
  default     = true
}

variable "vpc_cidr" {
  description = "VPC の CIDR ブロック。/16 を想定し、ここから /24 のサブネットを切り出す"
  type        = string
  default     = "10.16.0.0/16"
}
