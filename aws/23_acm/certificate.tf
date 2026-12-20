# パブリック証明書を us-east-1 に要求する。
# この時点では「検証保留中」で、DNS 検証が済むまで発行されない。
resource "aws_acm_certificate" "site" {
  provider = aws.us_east_1

  domain_name               = var.domain_name
  subject_alternative_names = var.subject_alternative_names
  validation_method         = "DNS"

  # ドメイン名や SAN を変えると証明書は作り直しになる。
  # 使用中の証明書は削除できないため、新しい証明書を先に作り、
  # CloudFront を付け替えてから古い証明書を消す順序にする。
  lifecycle {
    create_before_destroy = true
  }
}

# ACM が指定する検証用 CNAME レコードをホストゾーンに作る。
# domain_validation_options は「証明書に載せる名前ごと」に 1 要素ある。
# example.com と *.example.com は同じ CNAME を指定されるため、
# 先頭の "*." を外した名前をキーにしてまとめ、同じレコードを二重に作らない。
resource "aws_route53_record" "validation" {
  for_each = {
    for dvo in aws_acm_certificate.site.domain_validation_options :
    trimprefix(dvo.domain_name, "*.") => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }...
  }

  zone_id = data.aws_route53_zone.this.zone_id
  name    = each.value[0].name
  type    = each.value[0].type
  records = [each.value[0].record]
  ttl     = 60

  # 検証用 CNAME は「アカウントとドメイン名」で決まり、証明書を作り直しても同じ値になる。
  # 以前の証明書のレコードが残っていても上書きして続行できるようにする。
  allow_overwrite = true
}

# 証明書が「発行済み」になるまで apply を待たせるためのリソース。
# AWS 上に実体は作られない。CloudFront はこのリソースの ARN を参照するため、
# 検証が終わる前にディストリビューションへ証明書を付けようとして失敗することがない。
resource "aws_acm_certificate_validation" "site" {
  provider = aws.us_east_1

  certificate_arn = aws_acm_certificate.site.arn
  validation_record_fqdns = [
    for record in aws_route53_record.validation : record.fqdn
  ]
}
