# 既定の provider。S3 バケットは東京リージョンに作る。
# CloudFront と Route 53 はグローバルサービスのため、こちらの provider で扱う。
provider "aws" {
  region = "ap-northeast-1"

  default_tags {
    tags = local.default_tags
  }
}

# CloudFront に付ける ACM 証明書は us-east-1 に作る必要がある。
# 証明書とその検証待ちリソースだけ、この alias 付き provider を指定する。
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = local.default_tags
  }
}
