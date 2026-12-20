resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "practice-terraform-05-site"
  description                       = "S3 origin of 05_cloudfront_extras"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# 04 ではマネージドポリシーを使ったが、ここでは自分でキャッシュポリシーを作る。
# キャッシュポリシーは「どれだけの時間キャッシュするか(TTL)」と
# 「何をキャッシュキーに含めるか」を決める。
resource "aws_cloudfront_cache_policy" "site" {
  name    = "practice-terraform-05-site"
  comment = "Static site of 05_cloudfront_extras"

  # 演習では変更をすぐ確認したいので、既定の TTL を短くしている。
  min_ttl     = 0
  default_ttl = var.default_ttl_seconds
  max_ttl     = 86400

  # 静的ファイルは Cookie・ヘッダー・クエリ文字列で内容が変わらないため、
  # どれもキャッシュキーに含めない。含めるほどキャッシュのヒット率が下がる。
  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_brotli = true
    enable_accept_encoding_gzip   = true

    cookies_config {
      cookie_behavior = "none"
    }

    headers_config {
      header_behavior = "none"
    }

    query_strings_config {
      query_string_behavior = "none"
    }
  }
}

# CloudFront Functions はエッジで動く軽量な JavaScript である。
# templatefile でテンプレートに変数を埋め込み、できた文字列をコードとして渡す。
# テンプレート内の ${index_document} が var.index_document の値に置き換わる。
# S3 の REST エンドポイントは /about/ を /about/index.html と解釈しないため、
# オリジンに届く前に関数で URL を書き換える。
resource "aws_cloudfront_function" "rewrite" {
  name    = "practice-terraform-05-rewrite"
  comment = "Append ${var.index_document} to directory URLs"
  runtime = "cloudfront-js-2.0"
  publish = true

  code = templatefile("${path.module}/functions/rewrite.js.tftpl", {
    index_document = var.index_document
  })
}

resource "aws_cloudfront_distribution" "site" {
  comment             = "practice-terraform 05_cloudfront_extras"
  enabled             = true
  default_root_object = var.index_document
  price_class         = "PriceClass_200"

  origin {
    origin_id                = local.s3_origin_id
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id       = local.s3_origin_id
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = aws_cloudfront_cache_policy.site.id
    compress               = true

    # viewer-request は、CloudFront がキャッシュを調べる前に実行される。
    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.rewrite.arn
    }
  }

  # 非公開バケットは存在しないキーに 403 を返す。それを自前の 404 ページに
  # 差し替え、ステータスコードも 404 にして返す。
  custom_error_response {
    error_code            = 403
    response_code         = 404
    response_page_path    = "/404.html"
    error_caching_min_ttl = 10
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
