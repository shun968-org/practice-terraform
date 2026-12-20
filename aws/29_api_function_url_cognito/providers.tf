provider "aws" {
  region = "ap-northeast-1"

  # この provider が作るすべてのリソースに共通のタグを付ける。
  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "29_api_function_url_cognito"
    }
  }
}

# CloudFront に付ける WAF の Web ACL は、us-east-1 にしか作れない。
# 同じ provider を、別名(alias)を付けてもう 1 つ定義する。
# リソース側で provider = aws.us_east_1 と書くと、こちらが使われる。
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = {
      Project  = "practice-terraform"
      Exercise = "29_api_function_url_cognito"
    }
  }
}
