data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "this" {
  for_each = local.vpcs

  cidr_block = each.value.cidr

  # ピアリングの DNS 解決オプション(peering.tf)を使うには、
  # 両方の VPC で DNS ホスト名を有効にしておく必要がある。
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${local.name}-${each.key}"
  }
}

# インターネットゲートウェイは、EC2 が SSM のエンドポイントへ出ていくために置く。
# NAT Gateway やインターフェイス型 VPC エンドポイントは時間課金のため使わない。
resource "aws_internet_gateway" "this" {
  for_each = local.vpcs

  vpc_id = aws_vpc.this[each.key].id

  tags = {
    Name = "${local.name}-${each.key}"
  }
}

# 2 つのサブネットを同じ AZ に置く。同じ AZ 内のピアリング通信には
# データ転送料金がかからないためである。
resource "aws_subnet" "public" {
  for_each = local.vpcs

  vpc_id            = aws_vpc.this[each.key].id
  cidr_block        = each.value.subnet_cidr
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "${local.name}-${each.key}-public"
  }
}

resource "aws_route_table" "public" {
  for_each = local.vpcs

  vpc_id = aws_vpc.this[each.key].id

  tags = {
    Name = "${local.name}-${each.key}-public"
  }
}

resource "aws_route" "internet" {
  for_each = local.vpcs

  route_table_id         = aws_route_table.public[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this[each.key].id
}

resource "aws_route_table_association" "public" {
  for_each = local.vpcs

  subnet_id      = aws_subnet.public[each.key].id
  route_table_id = aws_route_table.public[each.key].id
}
