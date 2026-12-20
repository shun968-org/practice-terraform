locals {
  name_prefix = "practice-terraform-24"

  default_tags = {
    Project  = "practice-terraform"
    Exercise = "24_aws_config"
  }

  # レコーダーに渡すロールの ARN である。
  # サービスリンクロールをここで作る場合と、既存のものを参照する場合を切り替える。
  config_role_arn = (
    var.create_service_linked_role
    ? aws_iam_service_linked_role.config[0].arn
    : data.aws_iam_role.config[0].arn
  )
}
