# このリージョンで使える AZ の一覧を取得する。
data "aws_availability_zones" "available" {
  state = "available"

  # Local Zone などを除き、通常の AZ だけを対象にする。
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

resource "aws_vpc" "this" {
  cidr_block = var.vpc_cidr

  # VPC 内で名前解決を使えるようにする。踏み台が RDS のエンドポイント名を
  # 引くためと、VPC エンドポイントのプライベート DNS のために必要である。
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = local.name
  }
}

# --- パブリックサブネット(踏み台用) ---
# 踏み台が Systems Manager へ「出ていく」ための経路として使う。
# 外から入ってくる通信はセキュリティグループで 1 つも許可しない。

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.this.id
  availability_zone = data.aws_availability_zones.available.names[0]
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 0)

  tags = {
    Name = "${local.name}-public"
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
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# --- 隔離サブネット(DB 用) ---
# インターネットへの経路を持たないサブネットである。
# DB 自体は 1 つの AZ にしか置かないが、DB サブネットグループは
# 2 つ以上の AZ のサブネットを要求するため、2 つ作る。

resource "aws_subnet" "isolated" {
  count = 2

  vpc_id            = aws_vpc.this.id
  availability_zone = data.aws_availability_zones.available.names[count.index]
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 10 + count.index)

  tags = {
    Name = "${local.name}-isolated-${count.index}"
  }
}

# route ブロックを書かないルートテーブルは、VPC 内向けの local ルートだけを持つ。
# VPC のメインルートテーブルに暗黙で頼らず、経路がないことをコードで示す。
resource "aws_route_table" "isolated" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${local.name}-isolated"
  }
}

resource "aws_route_table_association" "isolated" {
  count = 2

  subnet_id      = aws_subnet.isolated[count.index].id
  route_table_id = aws_route_table.isolated.id
}
