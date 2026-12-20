# EC2 を 1 台置くだけの最小の VPC。
# パブリックサブネット 1 つだけにして、NAT Gateway を作らない。
resource "aws_vpc" "this" {
  cidr_block           = "10.25.0.0/16"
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

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(aws_vpc.this.cidr_block, 8, 0)
  availability_zone = data.aws_availability_zones.available.names[0]

  tags = {
    Name = "${local.name}-public"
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

# インバウンドのルールを 1 つも作らない。
# Session Manager もエージェントも、インスタンスから外向きに接続するためである。
resource "aws_security_group" "instance" {
  name_prefix = "${local.name}-instance-"
  description = "No inbound. Outbound HTTPS only."
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-instance"
  }
}

# パッケージの取得、SSM、CloudWatch Logs への送信はすべて HTTPS である。
resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.instance.id
  description       = "HTTPS to package repositories and AWS APIs"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}
