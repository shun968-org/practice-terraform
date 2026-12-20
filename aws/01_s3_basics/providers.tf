provider "aws" {
  region = var.aws_region

  # default_tags に書いたタグは、この provider で作るすべてのリソースに付く。
  # リソースごとに tags を書かなくても、何の演習で作ったものかを追える。
  default_tags {
    tags = local.default_tags
  }
}
