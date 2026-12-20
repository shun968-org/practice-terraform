# 画面のファイルを置くバケット。04_static_site と同じく非公開のままにし、
# CloudFront(OAC)からの読み取りだけをバケットポリシーで許可する。
resource "aws_s3_bucket" "site" {
  bucket_prefix = "practice-terraform-27-"
  force_destroy = true
}

resource "aws_s3_object" "index" {
  bucket       = aws_s3_bucket.site.id
  key          = "index.html"
  source       = "${path.module}/site/index.html"
  source_hash  = filemd5("${path.module}/site/index.html")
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

# 注文を保存するテーブル。この演習の主題は API の入口であるため、
# データベースは設定の少ない DynamoDB にしている(DSQL は 09_dsql で扱う)。
# PAY_PER_REQUEST は読み書きの回数だけ課金され、使わなければ料金がかからない。
resource "aws_dynamodb_table" "orders" {
  name         = "${local.name_prefix}-orders"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}
