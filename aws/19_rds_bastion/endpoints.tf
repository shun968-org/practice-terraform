# bastion_use_vpc_endpoints が true のときだけ使う、任意の構成である。
# 踏み台をインターネットに一切出さず、VPC の中から Systems Manager に接続する。
# エンドポイントは 1 つずつ時間課金されるため、踏み台がある間だけ作る。

data "aws_region" "current" {}

resource "aws_security_group" "endpoints" {
  count = local.endpoints_enabled ? 1 : 0

  name_prefix = "${local.name}-endpoints-"
  description = "Interface endpoints. HTTPS from the bastion only"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-endpoints"
  }
}

resource "aws_vpc_security_group_ingress_rule" "endpoints_from_bastion" {
  count = local.endpoints_enabled ? 1 : 0

  security_group_id            = aws_security_group.endpoints[0].id
  description                  = "HTTPS from the bastion"
  referenced_security_group_id = aws_security_group.bastion.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

# for_each に空の set を渡すと 1 つも作られない。count の 0 と同じ考え方である。
resource "aws_vpc_endpoint" "ssm" {
  for_each = local.ssm_endpoint_services

  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.${each.key}"
  vpc_endpoint_type = "Interface"

  # 踏み台と同じサブネットにだけ置く。AZ を増やすとその分だけ課金が増える。
  subnet_ids         = [aws_subnet.isolated[0].id]
  security_group_ids = [aws_security_group.endpoints[0].id]

  # ssm.ap-northeast-1.amazonaws.com などの通常の名前が、VPC 内では
  # エンドポイントのプライベート IP に解決されるようにする。
  private_dns_enabled = true

  tags = {
    Name = "${local.name}-${each.key}"
  }
}
