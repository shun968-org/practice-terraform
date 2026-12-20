output "bastion_instance_id" {
  description = "踏み台 EC2 のインスタンス ID。create_bastion が false のときは null"
  value       = one(aws_instance.bastion[*].id)
}

output "db_address" {
  description = "DB エンドポイントのホスト名。フェイルオーバーしても変わらない"
  value       = aws_db_instance.this.address
}

output "db_identifier" {
  description = "DB インスタンス識別子。AWS CLI で DB を指定するときに使う"
  value       = aws_db_instance.this.identifier
}

output "db_name" {
  description = "最初に作られるデータベースの名前"
  value       = aws_db_instance.this.db_name
}

output "isolated_subnet_cidrs" {
  description = "isolated サブネットの CIDR(AZ 名ごと)。エンドポイントの IP がどの AZ かを調べるのに使う"
  value       = { for az, subnet in aws_subnet.isolated : az => subnet.cidr_block }
}

output "master_user_secret_arn" {
  description = "マスターパスワードが保管されている Secrets Manager シークレットの ARN"
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}

output "master_username" {
  description = "マスターユーザー名"
  value       = aws_db_instance.this.username
}
