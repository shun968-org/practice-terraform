# AWS が用意しているマネージドキャッシュポリシーを名前で引く。
# 既定の Managed-CachingDisabled は毎回オリジンに問い合わせるため、
# フェイルオーバーの様子をそのまま観察できる。
data "aws_cloudfront_cache_policy" "this" {
  name = var.cache_policy_name
}

# OAC は「CloudFront が S3 へのリクエストに署名する」という設定である。
# リージョンに依存しないため、2 つのオリジンで 1 つを共用する。
resource "aws_cloudfront_origin_access_control" "this" {
  name                              = "practice-terraform-18"
  description                       = "practice-terraform 18_cloudfront_failover"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "this" {
  enabled             = true
  comment             = "practice-terraform 18_cloudfront_failover"
  default_root_object = "index.html"
  # 日本のエッジを含む範囲で、料金の高い地域を除く。
  price_class = "PriceClass_200"

  # プライマリオリジン(東京)。
  # リージョン入りのドメイン名を使い、どのリージョンのバケットかを明示する。
  origin {
    origin_id                = local.origin_id_primary
    domain_name              = aws_s3_bucket.primary.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.this.id
  }

  # セカンダリオリジン(大阪)。
  origin {
    origin_id                = local.origin_id_secondary
    domain_name              = aws_s3_bucket.secondary.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.this.id
  }

  # オリジングループ。2 つのオリジンをまとめ、切り替えの条件を決める。
  origin_group {
    origin_id = local.origin_group_id

    # プライマリがこのステータスコードを返したら、同じリクエストを
    # セカンダリに送り直す。
    failover_criteria {
      status_codes = var.failover_status_codes
    }

    # member は書いた順に意味を持つ。1 つ目がプライマリになる。
    member {
      origin_id = local.origin_id_primary
    }

    member {
      origin_id = local.origin_id_secondary
    }
  }

  default_cache_behavior {
    # 個別のオリジンではなく、オリジングループを転送先にする。
    target_origin_id       = local.origin_group_id
    viewer_protocol_policy = "redirect-to-https"
    # フェイルオーバーは GET / HEAD / OPTIONS のリクエストでだけ起きる。
    allowed_methods = ["GET", "HEAD"]
    cached_methods  = ["GET", "HEAD"]
    cache_policy_id = data.aws_cloudfront_cache_policy.this.id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # 独自ドメインを使わず、*.cloudfront.net の証明書を使う。
  viewer_certificate {
    cloudfront_default_certificate = true
  }
}
