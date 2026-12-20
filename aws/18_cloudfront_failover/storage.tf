# 2 つのリージョンに、同じ構成のバケットとオブジェクトを 1 組ずつ作る。
# provider は for_each で切り替えられないため、リソースをリージョンごとに書く。
#
# 新しいバケットは既定でパブリックアクセスがブロックされ、非公開になる。
# 読み取りは、バケットポリシーで CloudFront にだけ許可する。

# --- プライマリ(東京) ---

resource "aws_s3_bucket" "primary" {
  bucket_prefix = "practice-terraform-18-pri-"
  force_destroy = true
}

# 2 つのバケットに同じテンプレートから作ったページを置く。
# どちらのオリジンが応答したか分かるよう、役割とリージョン名だけを変える。
resource "aws_s3_object" "primary_index" {
  bucket = aws_s3_bucket.primary.id
  key    = "index.html"
  content = templatefile("${path.module}/site/index.html.tftpl", {
    role   = "primary"
    region = var.primary_region
  })
  # 指定しないとブラウザがダウンロードしようとするため、HTML と明示する。
  content_type = "text/html; charset=utf-8"
}

# OAC を使う場合、CloudFront は自分の distribution の ARN を付けて
# S3 にアクセスする。その distribution からの GetObject だけを許可する。
data "aws_iam_policy_document" "primary" {
  statement {
    sid       = "AllowCloudFrontServicePrincipalReadOnly"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.primary.arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.this.arn]
    }
  }
}

# simulate_primary_failure が true のときは count が 0 になり、
# このポリシーが削除される。CloudFront は東京のバケットを読めなくなり、
# S3 から 403 を受け取る。これをプライマリオリジンの障害に見立てる。
resource "aws_s3_bucket_policy" "primary" {
  count = var.simulate_primary_failure ? 0 : 1

  bucket = aws_s3_bucket.primary.id
  policy = data.aws_iam_policy_document.primary.json
}

# --- セカンダリ(大阪) ---

resource "aws_s3_bucket" "secondary" {
  provider = aws.secondary

  bucket_prefix = "practice-terraform-18-sec-"
  force_destroy = true
}

resource "aws_s3_object" "secondary_index" {
  provider = aws.secondary

  bucket = aws_s3_bucket.secondary.id
  key    = "index.html"
  content = templatefile("${path.module}/site/index.html.tftpl", {
    role   = "secondary"
    region = var.secondary_region
  })
  content_type = "text/html; charset=utf-8"
}

data "aws_iam_policy_document" "secondary" {
  statement {
    sid       = "AllowCloudFrontServicePrincipalReadOnly"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.secondary.arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.this.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "secondary" {
  provider = aws.secondary

  bucket = aws_s3_bucket.secondary.id
  policy = data.aws_iam_policy_document.secondary.json
}
