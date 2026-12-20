# Aurora DSQL クラスター(シングルリージョン)。
# VPC もインスタンスサイズも指定しない。クラスター ID は AWS が自動で決める。
resource "aws_dsql_cluster" "this" {
  # 演習用なので destroy で消せるよう削除保護を無効にする。
  deletion_protection_enabled = false

  tags = {
    Name = var.name_prefix
  }
}
