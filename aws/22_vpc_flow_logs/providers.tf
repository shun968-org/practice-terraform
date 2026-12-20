provider "aws" {
  region = "ap-northeast-1"

  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "22_vpc_flow_logs"
    }
  }
}
