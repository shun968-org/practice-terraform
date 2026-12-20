# 画面のファイルを置くバケット。04_static_site と同じく非公開のままにし、
# CloudFront(OAC)からの読み取りだけをバケットポリシーで許可する。
resource "aws_s3_bucket" "site" {
  bucket_prefix = "practice-terraform-29-"
  force_destroy = true
}

# 画面はテンプレートから作る。ログインに使うアプリクライアントの ID と
# リージョンは apply するまで決まらないため、templatefile で埋め込む。
resource "aws_s3_object" "index" {
  bucket = aws_s3_bucket.site.id
  key    = "index.html"
  content = templatefile("${path.module}/site/index.html.tftpl", {
    client_id = aws_cognito_user_pool_client.web.id
    region    = data.aws_region.current.region
  })
  content_type = "text/html; charset=utf-8"
}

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

data "aws_region" "current" {}

# 注文を保存するテーブル。パーティションキーを利用者の ID にする。
# 関数は「トークンから取り出した利用者の ID」をキーに読み書きするため、
# ほかの利用者の注文には届かない。これが認可である。
resource "aws_dynamodb_table" "orders" {
  name         = "${local.name_prefix}-orders"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "user_id"
  range_key    = "id"

  attribute {
    name = "id"
    type = "S"
  }

  attribute {
    name = "user_id"
    type = "S"
  }
}
