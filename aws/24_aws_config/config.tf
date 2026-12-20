# AWS Config 用のサービスリンクロール(AWSServiceRoleForConfig)である。
# アカウントに 1 つしか存在できず、すでにある場合は作成が失敗する。
# その場合は create_service_linked_role = false にして既存のものを参照する。
resource "aws_iam_service_linked_role" "config" {
  count = var.create_service_linked_role ? 1 : 0

  aws_service_name = "config.amazonaws.com"
}

data "aws_iam_role" "config" {
  count = var.create_service_linked_role ? 0 : 1

  name = "AWSServiceRoleForConfig"
}

# レコーダーは 1 アカウントの 1 リージョンに 1 つしか作れない。
# 同じ名前の既存レコーダーがあると設定を上書きしてしまうため、
# よくある "default" を避けて演習専用の名前を付ける。
# 別名の既存レコーダーがある場合は、上限超過のエラーで作成が止まる。
resource "aws_config_configuration_recorder" "this" {
  name     = local.name_prefix
  role_arn = local.config_role_arn

  # 全リソースを記録すると設定項目の数だけ課金が増える。
  # all_supported を false にし、列挙したリソースタイプだけを記録する。
  # resource_types を使うときは、3 つの設定をこの組み合わせに揃える必要がある。
  recording_group {
    all_supported                 = false
    include_global_resource_types = false
    resource_types                = var.recorded_resource_types

    recording_strategy {
      use_only = "INCLUSION_BY_RESOURCE_TYPES"
    }
  }

  # CONTINUOUS は変更のたびに記録する。DAILY は 1 日 1 回、変化があれば記録する。
  recording_mode {
    recording_frequency = var.recording_frequency
  }
}

# 配信チャネルはレコーダーが存在しないと作れない。
# また、作成時にバケットへの書き込み権限が検査されるため、
# バケットポリシーも先に作る。参照だけでは順序が決まらないので depends_on で明示する。
resource "aws_config_delivery_channel" "this" {
  name           = local.name_prefix
  s3_bucket_name = aws_s3_bucket.delivery.bucket

  depends_on = [
    aws_config_configuration_recorder.this,
    aws_s3_bucket_policy.delivery,
  ]
}

# レコーダーは作っただけでは記録を始めない。開始と停止はこのリソースで管理する。
# 開始には配信チャネルが必要なので、配信チャネルの後に作る。
# destroy では逆順になり、記録を止めてから配信チャネルとレコーダーを消す。
resource "aws_config_configuration_recorder_status" "this" {
  name       = aws_config_configuration_recorder.this.name
  is_enabled = true

  depends_on = [aws_config_delivery_channel.this]
}
