# このリージョンで使える AZ の一覧を取得する。AZ 名をコードに直接書かない
# ことで、アカウントやリージョンが変わっても同じコードが動く。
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

  # VPC 内のリソースにパブリック DNS 名を付けられるようにする。
  enable_dns_hostnames = true

  tags = {
    Name = local.name
  }
}

# count: 同じ形のリソースを「個数」で複製する。count.index は 0 始まり。
# リソースは aws_subnet.public[0]、aws_subnet.public[1] のように参照する。
resource "aws_subnet" "public" {
  count = var.az_count

  vpc_id            = aws_vpc.this.id
  availability_zone = data.aws_availability_zones.available.names[count.index]

  # cidrsubnet(元の CIDR, 追加するビット数, 何番目か) でサブネットの CIDR を
  # 計算する。10.0.0.0/16 に 8 ビット足すと /24 になり、
  # 0 番目は 10.0.0.0/24、1 番目は 10.0.1.0/24 になる。
  cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index)

  # このサブネットで起動したインスタンスにパブリック IP を自動で割り当てる。
  map_public_ip_on_launch = true

  tags = {
    Name = "${local.name}-public-${count.index}"
  }
}

# インターネットゲートウェイ: VPC とインターネットの出入口である。
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = local.name
  }
}

# サブネットが「パブリック」になるのは、IGW 向けのデフォルトルートを持つ
# ルートテーブルに関連付けられたときである。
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

# サブネットと同じ数だけ関連付けを作る。count.index で対になるサブネットを選ぶ。
resource "aws_route_table_association" "public" {
  count = var.az_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}
