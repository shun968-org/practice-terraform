# DB サブネットグループ: RDS に「DB を置いてよいサブネットの集合」を伝える。
# 2 つ以上の AZ のサブネットが必要である。
# マルチ AZ では、RDS がこの中からプライマリ用とスタンバイ用の AZ を選ぶ。
resource "aws_db_subnet_group" "this" {
  name_prefix = "${local.name}-"
  subnet_ids  = [for subnet in aws_subnet.isolated : subnet.id]

  tags = {
    Name = local.name
  }
}

# DB 用のセキュリティグループ。
# インバウンドのルールは踏み台を作ったときだけ追加される(bastion.tf)。
# 踏み台がなければ、どこからも接続できない。
resource "aws_security_group" "db" {
  name_prefix = "${local.name}-db-"
  description = "RDS PostgreSQL"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-db"
  }
}

resource "aws_db_instance" "this" {
  identifier_prefix = "${local.name}-"

  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = "practice"
  username = "postgres"

  # マスターパスワードを RDS に生成させ、Secrets Manager に保管させる。
  # password を指定しないため、コードにも変数にも state にもパスワードが残らない。
  manage_master_user_password = true

  # true にすると、別の AZ に同期レプリケーションされるスタンバイが作られる。
  # スタンバイは読み取りにも使えない待機専用で、障害時にプライマリへ昇格する。
  multi_az = var.multi_az

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false

  # multi_az などの変更を、次のメンテナンスウィンドウまで待たずにすぐ反映する。
  apply_immediately = true

  # --- 以下は演習用の設定。本番では逆にする。 ---
  # 自動バックアップを無効にして、作成と削除を速くする。
  backup_retention_period = 0
  # destroy 時に最終スナップショットを取らず、削除保護も付けない。
  skip_final_snapshot = true
  deletion_protection = false
}
