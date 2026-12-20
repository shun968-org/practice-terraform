locals {
  # 2 つの provider で同じタグを使うため、local 値にまとめる。
  default_tags = {
    Project  = "practice-terraform"
    Exercise = "17_multi_region_data"
  }
}
