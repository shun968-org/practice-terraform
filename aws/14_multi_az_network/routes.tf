# --- public: 全 AZ で 1 つのルートテーブルを共有する ---
# 行き先(インターネットゲートウェイ)は VPC に 1 つで AZ に依存しないため。

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${local.name}-public"
  }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  for_each = local.azs

  subnet_id      = aws_subnet.public[each.key].id
  route_table_id = aws_route_table.public.id
}

# --- private: AZ ごとにルートテーブルを分ける ---
# NAT Gateway は AZ に属するため、AZ ごとに行き先を変えられるようにしておく。
# single のときも AZ の数だけ作り、どれも同じ NAT Gateway を指す。
# こうすると single と per_az の差が「NAT Gateway の数」と「経路の行き先」
# だけになり、切り替えてもルートテーブルやその関連付けは作り直されない。

resource "aws_route_table" "private" {
  for_each = local.azs

  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${local.name}-private-${each.key}"
  }
}

resource "aws_route" "private_nat" {
  for_each = local.azs

  route_table_id         = aws_route_table.private[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[local.nat_az_for[each.key]].id
}

resource "aws_route_table_association" "private" {
  for_each = local.azs

  subnet_id      = aws_subnet.private[each.key].id
  route_table_id = aws_route_table.private[each.key].id
}

# --- isolated: デフォルトルートを持たないルートテーブルを共有する ---
# 関連付けを省くと VPC のメインルートテーブルが使われる。
# 「外への経路がない」ことを明示するため、専用のルートテーブルを作る。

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
