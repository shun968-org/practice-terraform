variable "bastion_enabled" {
  description = "踏み台サーバを作るかどうか。DB に接続するときだけ true にし、終わったら false に戻す"
  type        = bool
  default     = false
}

variable "bastion_instance_type" {
  description = "踏み台の EC2 インスタンスタイプ。AMI が arm64 用のため Graviton 系(t4g など)を指定する"
  type        = string
  default     = "t4g.nano"
}

variable "bastion_use_vpc_endpoints" {
  description = "true にすると踏み台をパブリック IP なしで隔離サブネットに置き、VPC エンドポイント経由で Systems Manager に接続する"
  type        = bool
  default     = false
}

variable "db_engine_version" {
  description = "RDS PostgreSQL のバージョン。メジャーバージョンだけを指定し、マイナーバージョンは RDS に任せる"
  type        = string
  default     = "17"
}

variable "db_instance_class" {
  description = "RDS のインスタンスクラス"
  type        = string
  default     = "db.t4g.micro"
}

variable "local_port" {
  description = "ポートフォワードで開発 PC 側に開くポート番号。PC 上の PostgreSQL と重ならない番号にする"
  type        = number
  default     = 15432

  validation {
    condition     = var.local_port >= 1024 && var.local_port <= 65535
    error_message = "local_port には 1024 から 65535 の値を指定する。"
  }
}

variable "vpc_cidr" {
  description = "VPC の CIDR ブロック。/16 を想定し、ここから /24 のサブネットを切り出す"
  type        = string
  default     = "10.19.0.0/16"
}
