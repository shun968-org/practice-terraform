# 監視対象の「アプリケーション」。呼び出し時のペイロードで指定したレベルの
# ログを出すだけの Lambda 関数である。関数 URL は作らず、aws lambda invoke で呼ぶ。

data "archive_file" "app" {
  type        = "zip"
  source_file = "${path.module}/src/app.py"
  output_path = "${path.module}/build/app.zip"
}

# Lambda がこのロールを引き受けるための信頼ポリシー。通知用の関数でも使う。
data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# ロググループを明示的に作り、保持期間を決める。
# Lambda に自動作成させると保持期間が無期限になり、destroy しても残る。
resource "aws_cloudwatch_log_group" "app" {
  name              = "/aws/lambda/${local.name_prefix}-app"
  retention_in_days = var.log_retention_in_days
}

resource "aws_iam_role" "app" {
  name_prefix        = "${local.name_prefix}-app-"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

# 自分のロググループへの書き込みだけを許可する。
data "aws_iam_policy_document" "app" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["${aws_cloudwatch_log_group.app.arn}:*"]
  }
}

resource "aws_iam_role_policy" "app" {
  name   = "logs"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.app.json
}

resource "aws_lambda_function" "app" {
  function_name = "${local.name_prefix}-app"
  role          = aws_iam_role.app.arn

  runtime       = "python3.13"
  handler       = "app.handler"
  architectures = ["arm64"]

  filename         = data.archive_file.app.output_path
  source_code_hash = data.archive_file.app.output_base64sha256

  # ログ形式は Text にする。Text では print した行がそのまま 1 件のログになる。
  # src/app.py は JSON を 1 行で print するため、ログは JSON として扱える。
  # log_format = "JSON" にすると Lambda がキー名やレベルによる絞り込みを決めるため、
  # この演習では形を自分で決められる print を選んでいる(README を参照)。
  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.app.name
  }

  # ロールにログ書き込みの権限が付いてから関数を作る。
  depends_on = [aws_iam_role_policy.app]
}
