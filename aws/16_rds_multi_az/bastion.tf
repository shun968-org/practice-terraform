# DB に接続して確認するための踏み台。var.create_bastion が true のときだけ作る。
# このファイルのリソースはすべて count = local.bastion_count を持ち、
# false のときは 0 個になる。そのとき VPC には外への出入り口が一切ない。
#
# 踏み台は SSH を使わず、Session Manager で入る。
# SSM Agent が Systems Manager へ接続するための外向きの経路が必要なので、
# 踏み台専用の public サブネットとインターネットゲートウェイを作る。
# DB 自体は isolated サブネットに置いたままで、公開しない。

resource "aws_internet_gateway" "bastion" {
  count = local.bastion_count

  vpc_id = aws_vpc.this.id

  tags = {
    Name = local.name
  }
}

resource "aws_subnet" "bastion" {
  count = local.bastion_count

  vpc_id            = aws_vpc.this.id
  availability_zone = local.az_names[0]
  # isolated サブネット(0 から連番)と重ならない番号を使う。
  cidr_block = cidrsubnet(var.vpc_cidr, 8, 100)

  tags = {
    Name = "${local.name}-bastion"
  }
}

resource "aws_route_table" "bastion" {
  count = local.bastion_count

  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${local.name}-bastion"
  }
}

resource "aws_route" "bastion_internet" {
  count = local.bastion_count

  route_table_id         = aws_route_table.bastion[0].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.bastion[0].id
}

resource "aws_route_table_association" "bastion" {
  count = local.bastion_count

  subnet_id      = aws_subnet.bastion[0].id
  route_table_id = aws_route_table.bastion[0].id
}

# 踏み台のセキュリティグループ。インバウンドのルールは 1 つも作らない。
# Session Manager は踏み台から外へ接続しに行く方式なので、受信ポートが不要である。
resource "aws_security_group" "bastion" {
  count = local.bastion_count

  name_prefix = "${local.name}-bastion-"
  description = "Bastion: no inbound, Session Manager only"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-bastion"
  }
}

resource "aws_vpc_security_group_egress_rule" "bastion_all" {
  count = local.bastion_count

  security_group_id = aws_security_group.bastion[0].id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# DB のセキュリティグループに、踏み台からの PostgreSQL 接続だけを許可する。
resource "aws_vpc_security_group_ingress_rule" "db_from_bastion" {
  count = local.bastion_count

  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from bastion"
  referenced_security_group_id = aws_security_group.bastion[0].id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

# --- Session Manager 用の IAM ロール ---

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "bastion" {
  count = local.bastion_count

  name_prefix        = "${local.name}-"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy_attachment" "bastion_ssm" {
  count = local.bastion_count

  role       = aws_iam_role.bastion[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "bastion" {
  count = local.bastion_count

  name_prefix = "${local.name}-"
  role        = aws_iam_role.bastion[0].name
}

# --- 踏み台インスタンス ---

# Amazon Linux 2023 の最新 AMI の ID を、AWS が公開している SSM パラメータから引く。
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_instance" "bastion" {
  count = local.bastion_count

  ami           = data.aws_ssm_parameter.al2023.insecure_value
  instance_type = "t4g.micro"

  subnet_id                   = aws_subnet.bastion[0].id
  vpc_security_group_ids      = [aws_security_group.bastion[0].id]
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.bastion[0].name

  # 起動時に PostgreSQL のクライアント(psql)を入れておく。
  user_data = <<-EOT
    #!/bin/bash
    dnf install -y postgresql17
  EOT

  # IMDSv2 を必須にする。
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = {
    Name = "${local.name}-bastion"
  }

  # AMI の公開パラメータが更新されるたびに踏み台が作り直されるのを防ぐ。
  lifecycle {
    ignore_changes = [ami]
  }

  # 外への経路ができてから起動させる(user data のパッケージ取得に必要)。
  depends_on = [
    aws_route.bastion_internet,
    aws_route_table_association.bastion,
  ]
}
