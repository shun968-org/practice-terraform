provider "aws" {
  region = "ap-northeast-1"

  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "12_alarm_slack"
    }
  }
}
