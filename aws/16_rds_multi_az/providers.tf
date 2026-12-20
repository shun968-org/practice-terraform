provider "aws" {
  region = "ap-northeast-1"

  # すべてのリソースに共通のタグを付け、どの演習で作ったものかを追えるようにする。
  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "16_rds_multi_az"
    }
  }
}
