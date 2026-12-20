locals {
  # DSQL クラスターのエンドポイントは「<クラスター ID>.dsql.<リージョン>.on.aws」
  # という決まった形式である。接続先とトークンの署名対象の両方で使うため、
  # 1 か所で組み立てる。
  dsql_endpoint = "${aws_dsql_cluster.this.identifier}.dsql.${var.region}.on.aws"

  function_name = "${var.name_prefix}-query"
}
