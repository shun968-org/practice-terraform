# 既定の provider。S3 バケットと CloudFront ディストリビューションに使う。
provider "aws" {
  region = "ap-northeast-1"

  default_tags {
    tags = local.default_tags
  }
}

# CloudFront 用(scope が CLOUDFRONT)の Web ACL は us-east-1 にしか作れない。
# 同じ provider を別リージョン向けにもう 1 つ定義し、alias で区別する。
# リソース側で `provider = aws.us_east_1` と書いたものだけがこちらを使う。
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = local.default_tags
  }
}
