resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "${local.name_prefix}-site"
  description                       = "S3 origin of 29_api_function_url_cognito"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# 関数 URL 用の OAC。CloudFront が関数 URL へのリクエストに SigV4 署名を付ける。
# 関数 URL 側は AWS_IAM 認証なので、署名のない直接アクセスは 403 になる。
resource "aws_cloudfront_origin_access_control" "lambda" {
  name                              = "${local.name_prefix}-lambda"
  description                       = "Lambda function URL origins of 29_api_function_url_cognito"
  origin_access_control_origin_type = "lambda"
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
# Host が cloudfront.net のままだと、関数 URL が自分宛てと判断できず拒否する。
data "aws_cloudfront_origin_request_policy" "all_viewer_except_host" {
  name = "Managed-AllViewerExceptHostHeader"
}

resource "aws_cloudfront_distribution" "site" {
  comment             = "practice-terraform 29_api_function_url_cognito"
  enabled             = true
  default_root_object = "index.html"
  price_class         = "PriceClass_200"

  # WAF の Web ACL を付ける。CloudFront の場合は ID ではなく ARN を渡す。
  web_acl_id = aws_wafv2_web_acl.cloudfront.arn

  origin {
    origin_id                = "s3-site"
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  # 関数 URL は関数ごとに別のドメインなので、操作の数だけオリジンを作る。
  # function_url は "https://<id>.lambda-url.<region>.on.aws/" の形で返るため、
  # 前後を削ってドメイン名だけにする。
  dynamic "origin" {
    for_each = local.operations

    content {
      origin_id                = "lambda-${origin.key}"
      domain_name              = trimsuffix(trimprefix(aws_lambda_function_url.op[origin.key].function_url, "https://"), "/")
      origin_access_control_id = aws_cloudfront_origin_access_control.lambda.id

      custom_origin_config {
        http_port              = 80
        https_port             = 443
        origin_protocol_policy = "https-only"
        origin_ssl_protocols   = ["TLSv1.2"]
      }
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

  # 操作ごとの振り分けルール。CloudFront が見るのはパスだけである。
  # 操作を 1 つ足すたびに、オリジンとこのルールが 1 つずつ増える。
  # 振り分けルールは、既定では 1 つのディストリビューションに 25 個までである。
  dynamic "ordered_cache_behavior" {
    for_each = local.operations

    content {
      path_pattern           = ordered_cache_behavior.value.path
      target_origin_id       = "lambda-${ordered_cache_behavior.key}"
      viewer_protocol_policy = "https-only"

      # 既定では GET と HEAD しか通さないため、POST などを通す設定にする。
      allowed_methods = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
      cached_methods  = ["GET", "HEAD"]

      cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
      origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer_except_host.id
    }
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
