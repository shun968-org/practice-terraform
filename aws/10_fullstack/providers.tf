# provider の設定はルートモジュールにだけ書く。
# 子モジュールは、ここで設定した provider をそのまま引き継ぐ。
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "10_fullstack"
    }
  }
}
