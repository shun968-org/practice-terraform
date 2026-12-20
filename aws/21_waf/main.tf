# WAF で守る対象となる静的サイト(S3 + CloudFront)を定義する。

# サイトのファイルを置く非公開バケット。CloudFront からだけ読めるようにする。
resource "aws_s3_bucket" "site" {
  bucket_prefix = "practice-terraform-21-"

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

  # ファイルの中身が変わったときに再アップロードさせる。
  etag = filemd5("${path.module}/site/index.html")
}

# CloudFront が S3 へのリクエストに署名するための設定(OAC)。
resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "${local.name}-oac"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# AWS が用意しているキャッシュポリシーを名前で引く。
data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

resource "aws_cloudfront_distribution" "site" {
  comment             = "${local.name} waf practice"
  enabled             = true
  default_root_object = "index.html"
  price_class         = "PriceClass_200"

  # この演習の IP セットは IPv4 だけを扱う。
  # IPv6 で接続されると自分の IP を登録しても一致しないため、IPv4 に限定する。
  is_ipv6_enabled = false

  # Web ACL の関連付け。CloudFront の場合は aws_wafv2_web_acl_association ではなく、
  # ディストリビューション側の web_acl_id に Web ACL の ARN を渡す。
  web_acl_id = aws_wafv2_web_acl.site.arn

  origin {
    origin_id                = "s3-site"
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id       = "s3-site"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # 独自ドメインを使わず、*.cloudfront.net の証明書をそのまま使う。
  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

# このディストリビューションからの読み取りだけをバケットに許可する。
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

  # パブリックアクセスブロックの設定と同時に更新すると失敗することがあるため順序を付ける。
  depends_on = [aws_s3_bucket_public_access_block.site]
}
