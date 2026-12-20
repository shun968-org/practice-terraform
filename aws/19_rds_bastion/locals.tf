locals {
  # DB に最初から作っておくデータベース名とマスターユーザー名。
  # パスワードはコードに書かず、RDS に生成と保管を任せる(database.tf を参照)。
  db_name     = "practice"
  db_username = "postgres"

  # インターフェース型 VPC エンドポイントを作るかどうか。
  # 時間課金のため、踏み台があるときだけ作る。
  endpoints_enabled = var.bastion_enabled && var.bastion_use_vpc_endpoints

  name = "practice-terraform-19"

  # Session Manager のために SSM Agent が通信する相手のサービス。
  # for_each で 1 件ずつエンドポイントにする(endpoints.tf を参照)。
  ssm_endpoint_services = local.endpoints_enabled ? toset([
    "ssm",
    "ssmmessages",
    "ec2messages",
  ]) : toset([])
}
