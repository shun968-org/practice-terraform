# 新しいバケットはパブリックアクセスブロックが既定で有効なため、非公開である。
# force_destroy を有効にし、オブジェクトが残っていても destroy で消せるようにする。
resource "aws_s3_bucket" "site" {
  bucket_prefix = "practice-terraform-05-"
  force_destroy = true
}

# for_each でファイルごとにリソースを作る。each.value が相対パスである。
# state 上のアドレスは aws_s3_object.site["css/style.css"] のようになる。
resource "aws_s3_object" "site" {
  for_each = local.site_files

  bucket      = aws_s3_bucket.site.id
  key         = each.value
  source      = "${local.site_dir}/${each.value}"
  source_hash = filemd5("${local.site_dir}/${each.value}")

  # 拡張子(最後の "." より後ろ)で表を引く。表にない拡張子は汎用の型にする。
  content_type = lookup(
    local.content_types,
    lower(reverse(split(".", each.value))[0]),
    "application/octet-stream",
  )
}

# CloudFront のサービスプリンシパルに、このディストリビューション経由の
# GetObject だけを許可する。ListBucket は許可しないため、存在しないキーへの
# リクエストに S3 は 404 ではなく 403 を返す(cdn.tf のエラー応答で扱う)。
data "aws_iam_policy_document" "site" {
  statement {
    sid       = "AllowCloudFrontRead"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.site.arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.site.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "site" {
  bucket = aws_s3_bucket.site.id
  policy = data.aws_iam_policy_document.site.json
}
