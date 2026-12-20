variable "bucket_prefix" {
  description = "バケット名の prefix。残りは自動生成される"
  type        = string
}

variable "force_destroy" {
  description = "オブジェクトが残っていてもバケットを削除できるようにするか"
  type        = bool
  default     = true
}

variable "source_dir" {
  description = "アップロードするファイルを置いたディレクトリ"
  type        = string
}
