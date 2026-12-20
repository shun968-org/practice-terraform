# セキュリティグループと IAM は料金がかからないため、踏み台の有無に関係なく
# 常に作っておく。踏み台を出し入れしても DB 側のルールが変わらない。

# --- 踏み台のセキュリティグループ ---
# インバウンドルールを 1 つも定義しない。Session Manager は踏み台の中の
# SSM Agent から Systems Manager へ接続しに行く仕組みのため、外から入る穴は要らない。

resource "aws_security_group" "bastion" {
  name_prefix = "${local.name}-bastion-"
  description = "Bastion host. No inbound rules"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-bastion"
  }
}

# SSM Agent が Systems Manager のエンドポイントへ HTTPS で接続するために使う。
resource "aws_vpc_security_group_egress_rule" "bastion_https" {
  security_group_id = aws_security_group.bastion.id
  description       = "HTTPS to Systems Manager endpoints"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# 宛先を CIDR ではなく「DB のセキュリティグループ」で指定する。
# DB の IP アドレスが変わってもルールを直す必要がない。
resource "aws_vpc_security_group_egress_rule" "bastion_to_db" {
  security_group_id            = aws_security_group.bastion.id
  description                  = "PostgreSQL to the database"
  referenced_security_group_id = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

# --- DB のセキュリティグループ ---
# アウトバウンドルールは定義しない。DB から外へ接続を始める必要がないためである。

resource "aws_security_group" "db" {
  name_prefix = "${local.name}-db-"
  description = "Database. PostgreSQL from the bastion only"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-db"
  }
}

# 送信元を「踏み台のセキュリティグループ」で指定する。
# このグループが付いたネットワークインターフェースからの通信だけが通る。
# 踏み台がいない間は、DB へ届く経路が 1 つもない状態になる。
resource "aws_vpc_security_group_ingress_rule" "db_from_bastion" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from the bastion"
  referenced_security_group_id = aws_security_group.bastion.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}
