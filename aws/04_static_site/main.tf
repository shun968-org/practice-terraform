# サイトのファイルを置くバケット。新しいバケットはパブリックアクセスブロックが
# 既定で有効なため、何も設定しなければ非公開のままである。
# force_destroy を有効にし、オブジェクトが残っていても destroy で消せるようにする。
resource "aws_s3_bucket" "site" {
  bucket_prefix = "practice-terraform-04-"
  force_destroy = true
}

# ローカルの HTML をバケットにアップロードする。
# content_type を指定しないとブラウザが HTML として表示せずダウンロードしてしまう。
# source_hash にファイルのハッシュを渡し、内容が変わったら再アップロードさせる。
resource "aws_s3_object" "index" {
  bucket       = aws_s3_bucket.site.id
  key          = "index.html"
  source       = "${path.module}/site/index.html"
  source_hash  = filemd5("${path.module}/site/index.html")
  content_type = "text/html; charset=utf-8"
}

# OAC(Origin Access Control)は、CloudFront が S3 へのリクエストに SigV4 署名を
# 付けるための設定である。これにより S3 側で「CloudFront からだけ」を判定できる。
resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "practice-terraform-04-site"
  description                       = "S3 origin of 04_static_site"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# data は、AWS にすでにあるものを調べるためのブロックである。
# resource と違って何も作らず、destroy しても何も消えない。情報を読むだけである。
#
# ここでは、キャッシュポリシーの ID を名前から調べている。
# Managed-CachingOptimized は AWS が全アカウントに最初から用意しているポリシーで、
# 自分で作る必要はない。ただしディストリビューションには名前ではなく ID で指定する。
# ID を直接書いても動くが、名前で調べるほうが何のポリシーかがコードから分かる。
data "aws_cloudfront_cache_policy" "caching_optimized" {
  name = "Managed-CachingOptimized"
}

resource "aws_cloudfront_distribution" "site" {
  comment             = "practice-terraform 04_static_site"
  enabled             = true
  default_root_object = "index.html"

  # 北米・欧州・アジア(日本を含む)のエッジだけを使い、料金を抑える。
  price_class = "PriceClass_200"

  # 静的ウェブサイトホスティングのエンドポイントではなく、
  # バケットの REST エンドポイントをオリジンにする。OAC はこちらでしか使えない。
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
    compress               = true
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # 独自ドメインを使わないため、*.cloudfront.net の既定の証明書を使う。
  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

# バケットポリシーの JSON を HCL で組み立てる data source。
# CloudFront のサービスプリンシパルに GetObject を許可し、Condition で
# このディストリビューションからのリクエストだけに絞る。
# Condition がないと、他人のディストリビューションからも読めてしまう。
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
