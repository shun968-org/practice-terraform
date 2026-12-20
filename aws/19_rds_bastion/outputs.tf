# 踏み台がないとき、踏み台に関する output は null になり、
# terraform output の一覧には表示されない。

output "bastion_instance_id" {
  description = "踏み台の EC2 インスタンス ID(踏み台がないときは null)"

  # one() は要素が 0 個のリストを null に、1 個のリストをその要素に変える。
  # count で作ったリソースを output に出すときの定番である。
  value = one(aws_instance.bastion[*].id)
}

output "db_address" {
  description = "RDS のエンドポイントのホスト名。VPC の中からだけ到達できる"
  value       = aws_db_instance.this.address
}

output "db_name" {
  description = "最初に作られるデータベースの名前"
  value       = aws_db_instance.this.db_name
}

output "db_port" {
  description = "RDS が待ち受けるポート番号"
  value       = aws_db_instance.this.port
}

output "db_secret_arn" {
  description = "マスターユーザーの名前とパスワードが入った Secrets Manager シークレットの ARN"
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}

output "db_username" {
  description = "マスターユーザーの名前"
  value       = aws_db_instance.this.username
}

output "local_port" {
  description = "ポートフォワードで開発 PC 側に開くポート番号"
  value       = var.local_port
}

output "ssm_port_forward_command" {
  description = "開発 PC でそのまま実行できるポートフォワード開始コマンド(踏み台がないときは null)"

  value = var.bastion_enabled ? join(" ", [
    "aws ssm start-session",
    "--region ${data.aws_region.current.region}",
    "--target ${aws_instance.bastion[0].id}",
    "--document-name AWS-StartPortForwardingSessionToRemoteHost",
    "--parameters '${jsonencode({
      host            = [aws_db_instance.this.address]
      portNumber      = [tostring(aws_db_instance.this.port)]
      localPortNumber = [tostring(var.local_port)]
    })}'",
  ]) : null
}
