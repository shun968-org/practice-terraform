provider "aws" {
  region = "ap-northeast-1"

  # すべてのリソースに共通のタグを付け、どの演習で作ったものかを追えるようにする。
  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "15_asg_multi_az"
    }
  }
}
