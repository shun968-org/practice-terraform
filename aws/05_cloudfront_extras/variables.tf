variable "default_ttl_seconds" {
  description = "オリジンが Cache-Control を返さないときに CloudFront がキャッシュする秒数"
  type        = number
  default     = 60
}

variable "index_document" {
  description = "ディレクトリの URL に補うファイル名(CloudFront Function に埋め込む)"
  type        = string
  default     = "index.html"
}
