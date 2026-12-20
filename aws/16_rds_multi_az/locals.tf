locals {
  name = "practice-terraform-16"

  # AZ 名をキー、連番を値にした map。サブネットの for_each に使う。
  az_names = slice(
    data.aws_availability_zones.available.names, 0, var.az_count
  )
  azs = { for index, name in local.az_names : name => index }

  # 踏み台まわりのリソースを作る数。count に渡して 0 個か 1 個かを切り替える。
  bastion_count = var.create_bastion ? 1 : 0
}
