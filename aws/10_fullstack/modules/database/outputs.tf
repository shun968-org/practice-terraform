output "cluster_arn" {
  description = "DSQL クラスターの ARN(IAM ポリシーの Resource に使う)"
  value       = aws_dsql_cluster.this.arn
}

output "cluster_identifier" {
  description = "DSQL クラスターの ID"
  value       = aws_dsql_cluster.this.identifier
}

output "endpoint" {
  description = "DSQL クラスターのエンドポイント(接続先ホスト名)"
  # エンドポイントは「<クラスター ID>.dsql.<リージョン>.on.aws」の形式である。
  # 組み立て方をモジュールの中に閉じ込め、利用側には結果だけを渡す。
  value = "${aws_dsql_cluster.this.identifier}.dsql.${data.aws_region.current.region}.on.aws"
}
