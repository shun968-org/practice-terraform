# 関数本体(自分で書いたコード)の zip。
data "archive_file" "function" {
  type        = "zip"
  source_file = "${path.module}/src/handler.py"
  output_path = "${path.module}/build/function.zip"
}

# PostgreSQL ドライバー(pg8000)を入れたレイヤーの zip。
# ドライバーは Lambda のランタイムに含まれないため、事前に
# pip で build/layer/python/ に入れておく(手順は README を参照)。
# リポジトリには第三者のコードを置かず、build/ は .gitignore で除外する。
data "archive_file" "layer" {
  type        = "zip"
  source_dir  = "${path.module}/build/layer"
  output_path = "${path.module}/build/layer.zip"
}

resource "aws_lambda_layer_version" "pg8000" {
  layer_name          = "${var.name_prefix}-pg8000"
  filename            = data.archive_file.layer.output_path
  source_code_hash    = data.archive_file.layer.output_base64sha256
  compatible_runtimes = ["python3.13"]
}

# ロググループを Terraform で先に作る。Lambda に自動作成させると
# 保持期間が無期限になり、destroy しても残るためである。
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = 7
}

resource "aws_lambda_function" "query" {
  function_name    = local.function_name
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.13"
  handler          = "handler.handler"
  filename         = data.archive_file.function.output_path
  source_code_hash = data.archive_file.function.output_base64sha256
  layers           = [aws_lambda_layer_version.pg8000.arn]

  # 接続の確立(TLS と認証)に時間がかかるため、既定の 3 秒より長くする。
  timeout     = 15
  memory_size = 256

  # VPC の設定(vpc_config)は書かない。DSQL のエンドポイントは
  # インターネット経由で到達でき、IAM 認証と TLS で保護されている。

  environment {
    variables = {
      DSQL_ENDPOINT = local.dsql_endpoint
    }
  }

  # ロググループと権限ができてから関数を作る。
  depends_on = [
    aws_cloudwatch_log_group.lambda,
    aws_iam_role_policy.lambda,
  ]
}
