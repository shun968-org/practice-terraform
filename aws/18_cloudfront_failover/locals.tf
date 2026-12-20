locals {
  default_tags = {
    Project  = "practice-terraform"
    Exercise = "18_cloudfront_failover"
  }

  # オリジンとオリジングループを結び付ける ID。
  # distribution の中で一意であればよい文字列である。
  origin_id_primary   = "s3-primary"
  origin_id_secondary = "s3-secondary"
  origin_group_id     = "s3-failover-group"
}
