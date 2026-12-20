output "compliant_bucket_name" {
  description = "準拠サンプルの S3 バケットの名前"
  value       = aws_s3_bucket.compliant.bucket
}

output "compliant_security_group_id" {
  description = "準拠サンプルのセキュリティグループの ID"
  value       = aws_security_group.compliant.id
}

output "config_role_arn" {
  description = "レコーダーが使う IAM ロールの ARN"
  value       = local.config_role_arn
}

output "delivery_bucket_name" {
  description = "AWS Config の配信先 S3 バケットの名前"
  value       = aws_s3_bucket.delivery.bucket
}

output "noncompliant_bucket_name" {
  description = "非準拠サンプルの S3 バケットの名前"
  value       = aws_s3_bucket.noncompliant.bucket
}

output "noncompliant_security_group_id" {
  description = "非準拠サンプルのセキュリティグループの ID"
  value       = aws_security_group.noncompliant.id
}

output "recorder_name" {
  description = "設定レコーダーの名前"
  value       = aws_config_configuration_recorder.this.name
}

output "restricted_ssh_rule_name" {
  description = "SSH の開放を評価する Config ルールの名前"
  value       = aws_config_config_rule.restricted_ssh.name
}

output "s3_versioning_rule_name" {
  description = "S3 のバージョニングを評価する Config ルールの名前"
  value       = aws_config_config_rule.s3_versioning.name
}
