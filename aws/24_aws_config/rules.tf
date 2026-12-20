# AWS マネージドルールは owner = "AWS" と識別子で指定する。
# ルールはレコーダーが存在しないと作れない。
# 記録が始まってから評価させるため、レコーダーの開始(status)に依存させる。

# S3 バケットのバージョニングが有効かを評価する。
resource "aws_config_config_rule" "s3_versioning" {
  name        = "${local.name_prefix}-s3-bucket-versioning-enabled"
  description = "S3 バケットのバージョニングが有効かを評価する"

  source {
    owner             = "AWS"
    source_identifier = "S3_BUCKET_VERSIONING_ENABLED"
  }

  depends_on = [aws_config_configuration_recorder_status.this]
}

# セキュリティグループが SSH(22)を 0.0.0.0/0 や ::/0 に開けていないかを評価する。
# ルール名は restricted-ssh だが、識別子は INCOMING_SSH_DISABLED である。
resource "aws_config_config_rule" "restricted_ssh" {
  name        = "${local.name_prefix}-restricted-ssh"
  description = "セキュリティグループが SSH を無制限に許可していないかを評価する"

  source {
    owner             = "AWS"
    source_identifier = "INCOMING_SSH_DISABLED"
  }

  depends_on = [aws_config_configuration_recorder_status.this]
}
