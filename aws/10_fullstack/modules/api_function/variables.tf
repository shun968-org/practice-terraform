variable "dsql_cluster_arn" {
  description = "接続を許可する DSQL クラスターの ARN"
  type        = string
}

variable "dsql_endpoint" {
  description = "接続先の DSQL クラスターのエンドポイント"
  type        = string
}

variable "layer_source_dir" {
  description = "レイヤーにするディレクトリ。直下に python/ があり、その中にドライバーを入れておく"
  type        = string
}

variable "log_retention_in_days" {
  description = "ロググループの保持日数"
  type        = number
  default     = 7
}

variable "name" {
  description = "Lambda 関数の名前。関連リソースの名前にも使う"
  type        = string
}
