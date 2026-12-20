output "dsql_cluster_arn" {
  description = "DSQL クラスターの ARN"
  value       = aws_dsql_cluster.this.arn
}

output "dsql_cluster_identifier" {
  description = "DSQL クラスターの ID"
  value       = aws_dsql_cluster.this.identifier
}

output "dsql_endpoint" {
  description = "DSQL クラスターのエンドポイント(接続先ホスト名)"
  value       = local.dsql_endpoint
}

output "function_name" {
  description = "DSQL に接続する Lambda 関数の名前"
  value       = aws_lambda_function.query.function_name
}
