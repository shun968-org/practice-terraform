variable "allowed_cidr" {
  description = "EC2 の open_port への接続を許可する送信元 CIDR(開発 PC のグローバル IP を /32 で指定する)"
  type        = string

  validation {
    condition     = can(cidrhost(var.allowed_cidr, 0))
    error_message = "allowed_cidr は 203.0.113.10/32 のような CIDR 形式で指定する。"
  }
}

variable "create_instance" {
  description = "通信を発生させるための EC2 を作るかどうか"
  type        = bool
  default     = true
}

variable "enable_cloudwatch_logs" {
  description = "CloudWatch Logs 向けのフローログ(デフォルト書式)を作るかどうか"
  type        = bool
  default     = true
}

variable "enable_s3" {
  description = "S3 向けのフローログ(カスタム書式)を作るかどうか"
  type        = bool
  default     = true
}

variable "instance_type" {
  description = "EC2 のインスタンスタイプ(AMI が arm64 のため Graviton 系を指定する)"
  type        = string
  default     = "t4g.micro"
}

variable "max_aggregation_interval" {
  description = "1 つのフローを 1 レコードにまとめる最大の集約間隔(秒)。60 または 600"
  type        = number
  default     = 60

  validation {
    condition     = contains([60, 600], var.max_aggregation_interval)
    error_message = "max_aggregation_interval は 60 または 600 を指定する。"
  }
}

variable "open_port" {
  description = "EC2 の Web サーバが待ち受け、allowed_cidr に開放する TCP ポート"
  type        = number
  default     = 80
}

variable "traffic_type" {
  description = "記録する通信の種類。ALL、ACCEPT、REJECT のいずれか"
  type        = string
  default     = "ALL"

  validation {
    condition     = contains(["ALL", "ACCEPT", "REJECT"], var.traffic_type)
    error_message = "traffic_type は ALL、ACCEPT、REJECT のいずれかを指定する。"
  }
}

variable "vpc_cidr" {
  description = "VPC の CIDR ブロック"
  type        = string
  default     = "10.22.0.0/16"
}
