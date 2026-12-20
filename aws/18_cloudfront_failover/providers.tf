# プライマリオリジン(東京)用。alias がないためデフォルトの provider になる。
# CloudFront はグローバルサービスのため、こちらの provider で作る。
provider "aws" {
  region = var.primary_region

  default_tags {
    tags = local.default_tags
  }
}

# セカンダリオリジン用。`provider = aws.secondary` と指定したリソースだけが
# このリージョンに作られる。
provider "aws" {
  alias  = "secondary"
  region = var.secondary_region

  default_tags {
    tags = local.default_tags
  }
}
