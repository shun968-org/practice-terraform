output "function_name" {
  description = "作成した Lambda 関数の名前"
  value       = aws_lambda_function.this.function_name
}

output "function_url" {
  description = "Lambda 関数 URL(認証なしで公開される)"
  value       = aws_lambda_function_url.this.function_url
}

output "log_group_name" {
  description = "Lambda のログが出力されるロググループの名前"
  value       = aws_cloudwatch_log_group.lambda.name
}

output "role_arn" {
  description = "Lambda の実行ロールの ARN"
  value       = aws_iam_role.lambda.arn
}
