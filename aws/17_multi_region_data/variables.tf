variable "primary_region" {
  description = "レプリケーション元のバケットを置くリージョン"
  type        = string
  default     = "ap-northeast-1"
}

variable "secondary_region" {
  description = "レプリケーション先のバケットを置くリージョン"
  type        = string
  default     = "ap-northeast-3"

  validation {
    condition     = var.secondary_region != var.primary_region
    error_message = "secondary_region は primary_region と異なるリージョンにする。"
  }
}
