output "cloudwatch_flow_log_id" {
  description = "CloudWatch Logs 向けフローログの ID(無効時は null)"
  value       = one(aws_flow_log.cloudwatch[*].id)
}

output "instance_id" {
  description = "EC2 インスタンスの ID(作らない場合は null)"
  value       = one(aws_instance.this[*].id)
}

output "instance_private_ip" {
  description = "EC2 のプライベート IP。フローログにはこのアドレスで記録される"
  value       = one(aws_instance.this[*].private_ip)
}

output "instance_public_ip" {
  description = "EC2 のパブリック IP。開発 PC からの接続先に使う"
  value       = one(aws_instance.this[*].public_ip)
}

output "log_group_name" {
  description = "フローログを出力する CloudWatch Logs のロググループ名(無効時は null)"
  value       = one(aws_cloudwatch_log_group.flow_logs[*].name)
}

output "s3_bucket_name" {
  description = "フローログを出力する S3 バケットの名前(無効時は null)"
  value       = one(aws_s3_bucket.flow_logs[*].bucket)
}

output "s3_flow_log_id" {
  description = "S3 向けフローログの ID(無効時は null)"
  value       = one(aws_flow_log.s3[*].id)
}

output "s3_log_prefix" {
  description = "S3 でフローログのオブジェクトが置かれるキーの prefix(無効時は null)"
  value = var.enable_s3 ? join("/", [
    "AWSLogs",
    data.aws_caller_identity.current.account_id,
    "vpcflowlogs",
    data.aws_region.current.region,
  ]) : null
}

output "vpc_id" {
  description = "フローログの対象になる VPC の ID"
  value       = aws_vpc.this.id
}
