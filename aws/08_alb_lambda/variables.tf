variable "enable_s3_endpoint" {
  description = "S3 のゲートウェイ型 VPC エンドポイントを作るかどうか(lambda_in_vpc と併用する)"
  type        = bool
  default     = false
}

variable "ingress_cidr" {
  description = "ALB への HTTP アクセスを許可する送信元の CIDR"
  type        = string
  default     = "0.0.0.0/0"
}

variable "lambda_in_vpc" {
  description = "Lambda 関数を VPC のプライベートサブネットに接続するかどうか"
  type        = bool
  default     = false
}

variable "log_retention_in_days" {
  description = "Lambda のロググループにログを保持する日数"
  type        = number
  default     = 7
}

variable "vpc_cidr" {
  description = "VPC の CIDR ブロック(/16 を想定する)"
  type        = string
  default     = "10.0.0.0/16"
}
