# 既存のパブリックホストゾーンを名前で探す。この演習ではゾーンを作らない。
data "aws_route53_zone" "this" {
  name         = var.zone_name
  private_zone = false
}

# 独自ドメイン名を CloudFront に向けるエイリアスレコード。
# IPv4 用の A と IPv6 用の AAAA を for_each で 2 つ作る。
# エイリアスレコードは Route 53 独自の機能で、ゾーンの頂点(example.com)にも置ける。
resource "aws_route53_record" "site" {
  for_each = toset(["A", "AAAA"])

  zone_id = data.aws_route53_zone.this.zone_id
  name    = var.domain_name
  type    = each.value

  alias {
    name    = aws_cloudfront_distribution.site.domain_name
    zone_id = aws_cloudfront_distribution.site.hosted_zone_id

    # CloudFront 向けのエイリアスではヘルスチェック評価を使わない。
    evaluate_target_health = false
  }
}
