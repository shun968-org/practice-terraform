# AWS 管理のキャッシュポリシーを名前で参照する。
data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

# CloudFront が S3 へのリクエストに署名するための設定(OAC)。
resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "practice-terraform-23-acm"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "site" {
  comment             = "practice-terraform 23_acm"
  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"

  # 代替ドメイン名(CNAME)。ここに書いた名前が証明書に含まれている必要がある。
  aliases = [var.domain_name]

  origin {
    origin_id                = local.origin_id
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id       = local.origin_id
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id
    compress               = true
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    # 証明書そのものではなく検証待ちリソースの ARN を参照し、発行済みになってから使う。
    acm_certificate_arn = aws_acm_certificate_validation.site.certificate_arn

    # SNI で証明書を出し分ける。"vip" は専用 IP を使い追加料金がかかる。
    ssl_support_method = "sni-only"

    # 既定値の TLSv1 は古いため、TLS 1.2 以上だけを受け付けるポリシーにする。
    minimum_protocol_version = "TLSv1.2_2021"
  }
}
