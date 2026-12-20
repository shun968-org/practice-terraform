provider "aws" {
  region = "ap-northeast-1"

  # すべてのリソースに共通のタグを付け、どの演習で作ったものかを追えるようにする。
  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "14_multi_az_network"
    }
  }
}
