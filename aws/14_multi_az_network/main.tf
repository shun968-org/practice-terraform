# 利用できる AZ はアカウントによって異なる(東京では 1b が使えないことがある)。
# AZ 名を直接書かず、data source で取得する。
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

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = local.name
  }
}

# public: インターネットゲートウェイへの経路を持つ。ALB や NAT Gateway を置く層。
resource "aws_subnet" "public" {
  for_each = local.azs

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block = cidrsubnet(
    var.vpc_cidr, 4, local.subnet_offsets.public + each.value
  )

  tags = {
    Name = "${local.name}-public-${each.key}"
    Tier = "public"
  }
}

# private: NAT Gateway 経由で外に出られるが、外からは入れない。アプリを置く層。
resource "aws_subnet" "private" {
  for_each = local.azs

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block = cidrsubnet(
    var.vpc_cidr, 4, local.subnet_offsets.private + each.value
  )

  tags = {
    Name = "${local.name}-private-${each.key}"
    Tier = "private"
  }
}

# isolated: インターネットへの経路を一切持たない。データベースを置く層。
resource "aws_subnet" "isolated" {
  for_each = local.azs

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block = cidrsubnet(
    var.vpc_cidr, 4, local.subnet_offsets.isolated + each.value
  )

  tags = {
    Name = "${local.name}-isolated-${each.key}"
    Tier = "isolated"
  }
}
