# locals はモジュール内で使い回す値に名前を付ける。
# variable と違い、外から値を渡して変えることはできない。
locals {
  exercise = "01_s3_basics"

  # バケット名の prefix を variable から組み立てる。
  bucket_prefix = "${var.project}-01-"

  default_tags = {
    Project  = var.project
    Exercise = local.exercise
  }
}
