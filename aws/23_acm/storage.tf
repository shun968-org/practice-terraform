# サイトのファイルを置く非公開バケット。CloudFront(OAC)からだけ読ませる。
resource "aws_s3_bucket" "site" {
  bucket_prefix = "practice-terraform-23-"

  # 練習用のため、オブジェクトが残っていても destroy で消せるようにする。
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "site" {
  bucket = aws_s3_bucket.site.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "index" {
  bucket       = aws_s3_bucket.site.id
  key          = "index.html"
  source       = "${path.module}/site/index.html"
  content_type = "text/html; charset=utf-8"

  # ファイルの内容が変わったら再アップロードさせる。
  etag = filemd5("${path.module}/site/index.html")
}

# このディストリビューションからの読み取りだけを許可する。
data "aws_iam_policy_document" "site" {
  statement {
    sid       = "AllowCloudFrontRead"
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

  # パブリックアクセスブロックの設定と同時に更新して競合しないようにする。
  depends_on = [aws_s3_bucket_public_access_block.site]
}
