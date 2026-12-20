# 利用できる AZ はアカウントによって異なるため、data source で取得する。
data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = local.name
  }
}

# isolated サブネット: インターネットへの経路を持たない。DB だけを置く。
# マルチ AZ のプライマリとスタンバイは、この中の別々の AZ に配置される。
resource "aws_subnet" "isolated" {
  for_each = local.azs

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, each.value)

  tags = {
    Name = "${local.name}-isolated-${each.key}"
  }
}

# 「外への経路がない」ことを明示するため、経路を追加しない専用のルートテーブルを作る。
resource "aws_route_table" "isolated" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${local.name}-isolated"
  }
}

resource "aws_route_table_association" "isolated" {
  for_each = local.azs

  subnet_id      = aws_subnet.isolated[each.key].id
  route_table_id = aws_route_table.isolated.id
}
