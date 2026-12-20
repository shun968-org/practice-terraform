locals {
  # 2 つの provider で同じタグを使うため、1 か所にまとめる。
  default_tags = {
    Project  = "practice-terraform"
    Exercise = "23_acm"
  }

  origin_id = "s3-site"
}
