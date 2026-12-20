# ロググループを Terraform で先に作る。
# Lambda に作らせると保持期間が「失効しない」になり、destroy でも残るためである。
resource "aws_cloudwatch_log_group" "lambda" {
  name              = local.lambda_log_group_name
  retention_in_days = var.log_retention_in_days
}

data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  name_prefix        = "${local.name}-lambda-"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

# 書き込み先をこの演習のロググループだけに絞る。
# ロググループは Terraform が作るため、logs:CreateLogGroup は与えない。
data "aws_iam_policy_document" "lambda_logs" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]

    resources = ["${aws_cloudwatch_log_group.lambda.arn}:*"]
  }
}

resource "aws_iam_role_policy" "lambda_logs" {
  name   = "write-logs"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.lambda_logs.json
}

data "archive_file" "lambda" {
  type        = "zip"
  source_file = "${path.module}/src/handler.py"
  output_path = "${path.module}/build/handler.zip"
}

resource "aws_lambda_function" "this" {
  function_name    = "${local.name}-app"
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.13"
  handler          = "handler.handler"
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256

  logging_config {
    # JSON にすると、標準の logging が出したログが 1 件 1 オブジェクトになる。
    log_format = "JSON"

    # レベルによる絞り込みは JSON 形式のときだけ使える。
    # コード側で setLevel() を呼ぶとそちらが優先されるため、ここで管理する。
    application_log_level = var.application_log_level
    system_log_level      = var.system_log_level

    # 既定の /aws/lambda/<関数名> ではなく、自分で作ったロググループに送る。
    log_group = aws_cloudwatch_log_group.lambda.name
  }

  # 権限が付く前に関数が呼ばれると、ログを書き込めないためである。
  depends_on = [aws_iam_role_policy.lambda_logs]
}
