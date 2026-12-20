# --- パッケージ ---

data "archive_file" "function" {
  type        = "zip"
  source_file = "${path.module}/src/handler.py"
  output_path = "${path.module}/build/function.zip"
}

# PostgreSQL ドライバーを入れたレイヤー。中身は呼び出し側が pip で用意する。
data "archive_file" "layer" {
  type        = "zip"
  source_dir  = var.layer_source_dir
  output_path = "${path.module}/build/layer.zip"
}

resource "aws_lambda_layer_version" "driver" {
  layer_name          = "${var.name}-driver"
  filename            = data.archive_file.layer.output_path
  source_code_hash    = data.archive_file.layer.output_base64sha256
  compatible_runtimes = ["python3.13"]
}

# --- IAM ---

data "aws_iam_policy_document" "assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  name_prefix        = "${var.name}-"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

data "aws_iam_policy_document" "this" {
  # 渡されたクラスターにだけ、admin ロールで接続できるようにする。
  statement {
    sid       = "ConnectToDsqlAsAdmin"
    actions   = ["dsql:DbConnectAdmin"]
    resources = [var.dsql_cluster_arn]
  }

  statement {
    sid       = "WriteLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.this.arn}:*"]
  }
}

resource "aws_iam_role_policy" "this" {
  name   = "dsql-connect-and-logs"
  role   = aws_iam_role.this.id
  policy = data.aws_iam_policy_document.this.json
}

# --- 関数 ---

resource "aws_cloudwatch_log_group" "this" {
  name              = "/aws/lambda/${var.name}"
  retention_in_days = var.log_retention_in_days
}

resource "aws_lambda_function" "this" {
  function_name    = var.name
  role             = aws_iam_role.this.arn
  runtime          = "python3.13"
  handler          = "handler.handler"
  filename         = data.archive_file.function.output_path
  source_code_hash = data.archive_file.function.output_base64sha256
  layers           = [aws_lambda_layer_version.driver.arn]
  timeout          = 15
  memory_size      = 256

  # vpc_config は書かない。Lambda を VPC の外に置けば、NAT Gateway なしで
  # DSQL のエンドポイントに到達できる。

  environment {
    variables = {
      DSQL_ENDPOINT = var.dsql_endpoint
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.this,
    aws_iam_role_policy.this,
  ]
}
