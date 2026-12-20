provider "aws" {
  region = "ap-northeast-1"

  # この provider で作るすべてのリソースに共通のタグを付ける。
  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "26_log_level_alert"
    }
  }
}
