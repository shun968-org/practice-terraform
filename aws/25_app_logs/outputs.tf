output "ec2_instance_id" {
  description = "EC2 インスタンスの ID(create_instance が false のときは null)"
  value       = one(aws_instance.app[*].id)
}

output "ec2_log_group_name" {
  description = "EC2 上のアプリのログを集めるロググループの名前"
  value       = aws_cloudwatch_log_group.ec2.name
}

output "lambda_function_name" {
  description = "Lambda 関数の名前"
  value       = aws_lambda_function.this.function_name
}

output "lambda_log_group_name" {
  description = "Lambda のログを集めるロググループの名前"
  value       = aws_cloudwatch_log_group.lambda.name
}
