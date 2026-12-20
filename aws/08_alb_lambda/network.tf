# ALB を置くための最小の VPC である。内容は 07_vpc と同じ考え方である。
# 2 AZ のパブリックサブネット(ALB 用)とプライベートサブネット(Lambda 用)を作る。
# NAT Gateway は作らない。
data "aws_region" "current" {}

data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

resource "aws_vpc" "this" {
  cidr_block = var.vpc_cidr

  # ゲートウェイ型エンドポイント経由で S3 に届くには、VPC の DNS で
  # S3 の名前を解決できる必要があるため、DNS の設定を両方とも有効にする。
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = local.name
  }
}

resource "aws_subnet" "public" {
  count = local.az_count

  vpc_id            = aws_vpc.this.id
  availability_zone = data.aws_availability_zones.available.names[count.index]
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index)

  tags = {
    Name = "${local.name}-public-${count.index}"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = local.name
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = {
    Name = "${local.name}-public"
  }
}

resource "aws_route_table_association" "public" {
  count = local.az_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# ALB 用のセキュリティグループ。インターネットからの HTTP だけを受け付ける。
resource "aws_security_group" "alb" {
  name_prefix = "${local.name}-alb-"
  description = "Allow HTTP to the ALB"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-alb"
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  description       = "Allow HTTP from the allowed CIDR"
  cidr_ipv4         = var.ingress_cidr
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

# コンソールで作ったセキュリティグループと同じく、アウトバウンドはすべて許可する。
resource "aws_vpc_security_group_egress_rule" "alb_all" {
  security_group_id = aws_security_group.alb.id
  description       = "Allow all outbound traffic"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ここから下は、Lambda を VPC に接続するパターン(lambda_in_vpc = true)で使う。
# サブネットなどは料金がかからないため、変数の値にかかわらず常に作る。
# こうすると変数の切り替えで変わるのが関数の設定だけになり、差分が読みやすい。
resource "aws_subnet" "private" {
  count = local.az_count

  vpc_id            = aws_vpc.this.id
  availability_zone = data.aws_availability_zones.available.names[count.index]
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 10)

  tags = {
    Name = "${local.name}-private-${count.index}"
  }
}

# プライベートサブネット用のルートテーブル。デフォルトルートを持たない。
# IGW にも NAT Gateway にも出られないため、インターネットへの経路がない。
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${local.name}-private"
  }
}

resource "aws_route_table_association" "private" {
  count = local.az_count

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# VPC に接続した Lambda 用のセキュリティグループ。
# ALB は Lambda のサービス API 経由で関数を呼ぶため、インバウンドルールは要らない。
resource "aws_security_group" "lambda" {
  name_prefix = "${local.name}-lambda-"
  description = "Allow HTTPS from the Lambda function"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-lambda"
  }
}

# AWS の API は HTTPS で呼ぶため、アウトバウンドは 443 だけを許可する。
# ゲートウェイ型エンドポイントを通る通信の宛先は S3 のパブリック IP のままである。
# そのため 0.0.0.0/0 の許可で足りる。より絞る場合は、cidr_ipv4 の代わりに
# prefix_list_id でエンドポイントのプレフィックスリストを指定する。
resource "aws_vpc_security_group_egress_rule" "lambda_https" {
  security_group_id = aws_security_group.lambda.id
  description       = "Allow HTTPS to AWS APIs"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# S3 のゲートウェイ型 VPC エンドポイント(enable_s3_endpoint = true のときだけ作る)。
# 関連付けたルートテーブルに「S3 宛てはエンドポイントへ」というルートが自動で入る。
# ゲートウェイ型は S3 と DynamoDB だけにあり、追加料金がかからない。
# ポリシーは指定せず、デフォルト(フルアクセス)のままにする。
resource "aws_vpc_endpoint" "s3" {
  count = var.enable_s3_endpoint ? 1 : 0

  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = {
    Name = "${local.name}-s3"
  }
}
