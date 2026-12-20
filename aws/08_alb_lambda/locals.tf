locals {
  # ALB とターゲットグループの名前は 32 文字までのため、短い名前にする。
  name = "practice-terraform-08"

  # 関数名とロググループ名の両方で使うため、1 か所にまとめる。
  function_name = "${local.name}-hello"

  # ALB は 2 つ以上の AZ のサブネットを必要とする。
  az_count = 2
}
