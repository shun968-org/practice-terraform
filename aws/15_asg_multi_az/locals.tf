locals {
  name = "practice-terraform-15"

  # AZ 名をキー、連番を値にした map。サブネットの for_each に使う。
  az_names = slice(
    data.aws_availability_zones.available.names, 0, var.az_count
  )
  azs = { for index, name in local.az_names : name => index }

  # AZ 名から AZ ID(apne1-az4 など)を引く対応表。
  # ゾーンシフトは AZ 名ではなく AZ ID で指定するため、output で見えるようにする。
  az_ids = {
    for index, name in data.aws_availability_zones.available.names :
    name => data.aws_availability_zones.available.zone_ids[index]
    if contains(local.az_names, name)
  }

  # Auto Scaling Group が起動するインスタンスには provider の default_tags が
  # 付かないため、同じタグを Auto Scaling Group の tag として渡す。
  instance_tags = merge(
    data.aws_default_tags.current.tags,
    { Name = local.name },
  )
}
