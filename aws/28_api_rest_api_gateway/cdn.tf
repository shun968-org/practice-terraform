resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "${local.name_prefix}-site"
  description                       = "S3 origin of 28_api_rest_api_gateway"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

# API の応答はキャッシュしない。キャッシュすると、古い一覧や
# ほかの利用者の応答を返してしまう。
data "aws_cloudfront_cache_policy" "caching_disabled" {
  name = "Managed-CachingDisabled"
}

# 利用者のリクエストのうち、何をオリジンに渡すかを決めるポリシー。
# クエリ文字列とヘッダーを渡すが、Host ヘッダーだけは渡さない。
# Host が cloudfront.net のままだと、API Gateway が自分宛てと判断できず拒否する。
data "aws_cloudfront_origin_request_policy" "all_viewer_except_host" {
  name = "Managed-AllViewerExceptHostHeader"
}

resource "aws_cloudfront_distribution" "site" {
  comment             = "practice-terraform 28_api_rest_api_gateway"
  enabled             = true
  default_root_object = "index.html"
  price_class         = "PriceClass_200"

  origin {
    origin_id                = "s3-site"
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  # API のオリジンは API Gateway の 1 つだけである。操作が増えても増えない。
  # api_endpoint は "https://<id>.execute-api.<region>.amazonaws.com" の形で返るため、
  # 先頭を削ってドメイン名だけにする。
  origin {
    origin_id   = "api-gateway"
    domain_name = trimprefix(aws_apigatewayv2_api.this.api_endpoint, "https://")

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  # 既定の振り分け先は S3(画面のファイル)である。
  default_cache_behavior {
    target_origin_id       = "s3-site"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id
    compress               = true
  }

  # /api/* はすべて API Gateway に渡す。振り分けルールはこの 1 つだけで、
  # どの関数に渡すかは API Gateway のルートが決める。
  ordered_cache_behavior {
    path_pattern           = "/api/*"
    target_origin_id       = "api-gateway"
    viewer_protocol_policy = "https-only"

    # 既定では GET と HEAD しか通さないため、POST などを通す設定にする。
    allowed_methods = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods  = ["GET", "HEAD"]

    cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer_except_host.id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}
