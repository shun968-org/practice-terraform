# セキュリティグループ本体にはルールを書かず、ルールは専用のリソースで
# 1 件ずつ定義する。AWS provider が推奨する現在の書き方である。
resource "aws_security_group" "web" {
  name_prefix = "${local.name}-web-"
  description = "Allow HTTP and HTTPS from the internet"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-web"
  }
}

# for_each: map や set の要素ごとにリソースを作る。each.key と each.value で
# 要素を参照する。リソースは ...ingress_rule.web["http"] のように参照する。
# count と違い、途中の要素を消してもほかの要素の番号がずれない。
resource "aws_vpc_security_group_ingress_rule" "web" {
  for_each = local.ingress_ports

  security_group_id = aws_security_group.web.id
  description       = "Allow ${each.key} from the internet"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
}

# AWS が自動で付ける「すべて許可」のアウトバウンドルールは、Terraform で
# セキュリティグループを作ると取り除かれる。必要なら明示して定義する。
resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.web.id
  description       = "Allow all outbound traffic"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
