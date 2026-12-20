# インバウンドは相手 VPC の CIDR からの ICMP と HTTP だけを許可する。
# インターネットからのインバウンドは 1 つも開けない。
# Session Manager は EC2 から SSM への外向き通信だけで成り立つため、SSH の許可も不要である。
resource "aws_security_group" "instance" {
  for_each = local.vpcs

  name_prefix = "${local.name}-${each.key}-"
  description = "Allow ICMP and HTTP from the peer VPC"
  vpc_id      = aws_vpc.this[each.key].id

  tags = {
    Name = "${local.name}-${each.key}"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# 別 VPC のセキュリティグループは、同じリージョンのピアリングであれば ID でも参照できる。
# ここでは仕組みが見えやすいよう、相手 VPC の CIDR で許可する。
resource "aws_vpc_security_group_ingress_rule" "icmp" {
  for_each = local.vpcs

  security_group_id = aws_security_group.instance[each.key].id
  description       = "ICMP from the peer VPC"
  cidr_ipv4         = local.vpcs[local.peer_of[each.key]].cidr
  ip_protocol       = "icmp"
  from_port         = -1
  to_port           = -1
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  for_each = local.vpcs

  security_group_id = aws_security_group.instance[each.key].id
  description       = "HTTP from the peer VPC"
  cidr_ipv4         = local.vpcs[local.peer_of[each.key]].cidr
  ip_protocol       = "tcp"
  from_port         = local.http_port
  to_port           = local.http_port
}

# 外向きはすべて許可する。SSM への HTTPS と、相手 VPC への ping / curl に使う。
resource "aws_vpc_security_group_egress_rule" "all" {
  for_each = local.vpcs

  security_group_id = aws_security_group.instance[each.key].id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
