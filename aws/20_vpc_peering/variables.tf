variable "create_instances" {
  description = "疎通確認用の EC2 を作るかどうか。false にするとピアリングなど無料の部分だけを残せる"
  type        = bool
  default     = true
}

variable "instance_type" {
  description = "疎通確認用の EC2 のインスタンスタイプ。AMI が arm64 のため Graviton 系を指定する"
  type        = string
  default     = "t4g.micro"
}
