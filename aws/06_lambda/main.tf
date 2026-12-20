# src/handler.py を zip に固める。apply のたびに Terraform が作り直すため、
# 出力先の build/ はコミットしない。
data "archive_file" "lambda" {
  type        = "zip"
  source_file = "${path.module}/src/handler.py"
  output_path = "${path.module}/build/hello.zip"
}

# ロググループを Terraform で作らない場合、Lambda が初回実行時に
# 保持期間が無期限のロググループを自動作成し、destroy しても残り続ける。
# 明示的に作ることで、保持期間を決め、destroy で一緒に消せるようにする。
resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = var.log_retention_in_days
}

resource "aws_lambda_function" "this" {
  function_name = local.function_name
  role          = aws_iam_role.lambda.arn

  # handler は「<ファイル名>.<関数名>」で指定する。
  runtime       = "python3.13"
  handler       = "handler.handler"
  architectures = ["arm64"]

  # zip の中身が変わるとハッシュが変わり、Terraform がコードの更新を検知する。
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256

  # 出力先のロググループを明示する。この参照によって、
  # ロググループが関数より先に作られる。
  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.lambda.name
  }

  # ロールにログ書き込みの権限が付いてから関数を作る。
  depends_on = [aws_iam_role_policy.logs]
}

# 関数 URL: API Gateway や ALB なしで Lambda を HTTPS で公開する。
# authorization_type = "NONE" は認証なしを意味し、URL を知っていれば
# 誰でも呼び出せる。演習が終わったら必ず destroy する。
resource "aws_lambda_function_url" "this" {
  function_name      = aws_lambda_function.this.function_name
  authorization_type = "NONE"
}

# 認証なしの関数 URL を公開するには、関数のリソースベースポリシーで
# 次の 2 つを両方とも許可する必要がある。片方だけでは 403 になる。
#   1. lambda:InvokeFunctionUrl (認証タイプが NONE の場合に限る)
#   2. lambda:InvokeFunction    (関数 URL 経由の呼び出しに限る)
resource "aws_lambda_permission" "function_url" {
  statement_id           = "AllowPublicInvokeFunctionUrl"
  action                 = "lambda:InvokeFunctionUrl"
  function_name          = aws_lambda_function.this.function_name
  principal              = "*"
  function_url_auth_type = "NONE"
}

resource "aws_lambda_permission" "invoke_via_function_url" {
  statement_id             = "AllowPublicInvokeViaFunctionUrl"
  action                   = "lambda:InvokeFunction"
  function_name            = aws_lambda_function.this.function_name
  principal                = "*"
  invoked_via_function_url = true
}
