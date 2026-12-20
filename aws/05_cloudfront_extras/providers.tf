provider "aws" {
  region = "ap-northeast-1"

  # この provider が作るすべてのリソースに共通のタグを付ける。
  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "05_cloudfront_extras"
    }
  }
}
