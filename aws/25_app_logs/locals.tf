locals {
  name = "practice-terraform-25"

  # ロググループ名は 2 つのアプリで同じ prefix にそろえる。
  # Logs Insights や `aws logs tail` で対象を選びやすくするためである。
  lambda_log_group_name = "/practice-terraform/25/lambda"
  ec2_log_group_name    = "/practice-terraform/25/ec2"

  # EC2 上のアプリが書き込むログファイル。
  # アプリ(ユーザーデータ)とエージェント設定の両方がこの値を使う。
  ec2_log_file = "/var/log/practice-app/app.log"
}
