# NAT Gateway は local.nat_azs に含まれる AZ にだけ作る。
# single なら 1 台、per_az なら AZ の数(var.az_count)だけ作る。

resource "aws_eip" "nat" {
  for_each = local.nat_azs

  domain = "vpc"

  tags = {
    Name = "${local.name}-nat-${each.key}"
  }

  # Elastic IP はインターネットゲートウェイがある VPC でしか使えない。
  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  for_each = local.nat_azs

  # NAT Gateway 自身は public サブネットに置く。
  subnet_id     = aws_subnet.public[each.key].id
  allocation_id = aws_eip.nat[each.key].id

  tags = {
    Name = "${local.name}-${each.key}"
  }

  depends_on = [aws_internet_gateway.this]
}
