variable "aws_region" {
  description = "リソースを作成するリージョン"
  type        = string
  default     = "ap-northeast-1"
}

variable "confirm_no_existing_recorder" {
  description = "このリージョンに既存のレコーダーがないことを確認したら true にする"
  type        = bool

  # レコーダーは 1 アカウントの 1 リージョンに 1 つしか作れない。
  # 既存の AWS Config を壊さないよう、確認を済ませるまで plan を通さない。
  validation {
    condition     = var.confirm_no_existing_recorder
    error_message = "README の「事前確認」を行い、既存のレコーダーがないことを確かめてから true にする。"
  }
}

variable "create_service_linked_role" {
  description = "AWSServiceRoleForConfig を作るなら true、既存のものを使うなら false"
  type        = bool
  default     = true
}

variable "enable_sample_versioning" {
  description = "非準拠サンプルのバケットでバージョニングを有効にするなら true"
  type        = bool
  default     = false
}

variable "recorded_resource_types" {
  description = "AWS Config で記録するリソースタイプ"
  type        = list(string)
  default = [
    "AWS::EC2::SecurityGroup",
    "AWS::S3::Bucket",
  ]

  validation {
    condition     = length(var.recorded_resource_types) > 0
    error_message = "リソースタイプを 1 つ以上指定する。"
  }
}

variable "recording_frequency" {
  description = "記録の頻度(CONTINUOUS または DAILY)"
  type        = string
  default     = "CONTINUOUS"

  validation {
    condition     = contains(["CONTINUOUS", "DAILY"], var.recording_frequency)
    error_message = "CONTINUOUS か DAILY を指定する。"
  }
}

variable "sample_ssh_cidr" {
  description = "非準拠サンプルのセキュリティグループで SSH を許可する送信元 CIDR"
  type        = string
  default     = "0.0.0.0/0"

  validation {
    condition     = can(cidrhost(var.sample_ssh_cidr, 0))
    error_message = "IPv4 の CIDR 形式で指定する(例: 203.0.113.10/32)。"
  }
}
