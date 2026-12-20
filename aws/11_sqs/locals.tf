locals {
  name_prefix = "practice-terraform-11"

  # Lambda のタイムアウト(秒)。キューの可視性タイムアウトはこの値から決める。
  lambda_timeout = 5
}
