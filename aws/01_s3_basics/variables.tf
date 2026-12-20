# variable は外から値を渡せる入力である。
# default があるものは、何も渡さなければその値が使われる。
variable "aws_region" {
  description = "リソースを作成する AWS リージョン"
  type        = string
  default     = "ap-northeast-1"
}

variable "project" {
  description = "プロジェクト名。バケット名の prefix と Project タグに使う"
  type        = string
  default     = "practice-terraform"
}
