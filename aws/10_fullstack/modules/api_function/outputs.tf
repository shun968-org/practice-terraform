output "function_arn" {
  description = "Lambda 関数の ARN"
  value       = aws_lambda_function.this.arn
}

output "function_name" {
  description = "Lambda 関数の名前"
  value       = aws_lambda_function.this.function_name
}

output "role_arn" {
  description = "Lambda 実行ロールの ARN"
  value       = aws_iam_role.this.arn
}
