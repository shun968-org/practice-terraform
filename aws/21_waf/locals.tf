locals {
  # Web ACL などリージョン内で一意であればよいリソースの名前に使う。
  name = "practice-terraform-21"

  # provider を 2 つ定義するため、タグを 1 か所にまとめて両方から参照する。
  default_tags = {
    Project  = "practice-terraform"
    Exercise = "21_waf"
  }
}
