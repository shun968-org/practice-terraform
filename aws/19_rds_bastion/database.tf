# DB を置けるサブネットの集まりを定義する。隔離サブネットだけを入れる。
resource "aws_db_subnet_group" "this" {
  name_prefix = "${local.name}-"
  subnet_ids  = aws_subnet.isolated[*].id
}

resource "aws_db_instance" "this" {
  identifier_prefix = "${local.name}-"

  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = local.db_name
  username = local.db_username

  # パスワードを Terraform に渡さず、RDS に生成させて Secrets Manager に保管させる。
  # コード、tfvars、state のどこにもパスワードが残らない。
  manage_master_user_password = true

  # インターネットから名前解決も到達もできないようにする。
  publicly_accessible    = false
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.db.id]

  # 踏み台の練習が目的のため、1 つの AZ にだけ置く。
  # マルチ AZ は 16_rds_multi_az で扱う。
  multi_az = false

  # 以下は「練習用にすぐ消せる」ための設定である。本番ではすべて逆にする。
  backup_retention_period  = 0
  delete_automated_backups = true
  deletion_protection      = false
  skip_final_snapshot      = true
  apply_immediately        = true
}
