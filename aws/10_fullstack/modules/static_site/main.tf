locals {
  # 拡張子から Content-Type を決める。指定しないとブラウザーが
  # HTML を表示せずダウンロードしてしまう。
  content_types = {
    css  = "text/css; charset=utf-8"
    html = "text/html; charset=utf-8"
    js   = "text/javascript; charset=utf-8"
    json = "application/json"
    png  = "image/png"
    svg  = "image/svg+xml"
  }
}

resource "aws_s3_bucket" "this" {
  bucket_prefix = var.bucket_prefix

  # 演習用なので、中身が残っていても destroy で消せるようにする。
  force_destroy = var.force_destroy
}

# バケットは非公開のままにし、CloudFront 経由でだけ読ませる。
resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# source_dir 以下のファイルを、相対パスをそのままキーにしてアップロードする。
resource "aws_s3_object" "this" {
  for_each = fileset(var.source_dir, "**")

  bucket = aws_s3_bucket.this.id
  key    = each.value
  source = "${var.source_dir}/${each.value}"
  # ファイルの中身が変わったら再アップロードさせる。
  etag = filemd5("${var.source_dir}/${each.value}")
  content_type = lookup(
    local.content_types,
    reverse(split(".", each.value))[0],
    "application/octet-stream",
  )
}
