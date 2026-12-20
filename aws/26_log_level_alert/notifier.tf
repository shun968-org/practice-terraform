# 方式 2: サブスクリプションフィルターで一致したログを Lambda に渡し、
# ログ本文を含む通知を SNS に発行する。
# アラームの通知には件数しか含まれないため、本文を見たいときはこの方式を使う。

data "archive_file" "notifier" {
  type        = "zip"
  source_file = "${path.module}/src/notifier.py"
  output_path = "${path.module}/build/notifier.zip"
}

# 通知用の関数のロググループ。アプリケーションのロググループとは別にする。
# このロググループにはサブスクリプションフィルターを付けない。
# 付けると「通知用の関数のログが通知用の関数を呼ぶ」ループになるためである。
resource "aws_cloudwatch_log_group" "notifier" {
  name              = "/aws/lambda/${local.name_prefix}-notifier"
  retention_in_days = var.log_retention_in_days
}

resource "aws_iam_role" "notifier" {
  name_prefix        = "${local.name_prefix}-notifier-"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

# 自分のロググループへの書き込みと、通知先トピックへの発行だけを許可する。
# アプリケーションのロググループには書き込めないため、ループは起こらない。
data "aws_iam_policy_document" "notifier" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["${aws_cloudwatch_log_group.notifier.arn}:*"]
  }

  statement {
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]
  }
}

resource "aws_iam_role_policy" "notifier" {
  name   = "notifier"
  role   = aws_iam_role.notifier.id
  policy = data.aws_iam_policy_document.notifier.json
}

resource "aws_lambda_function" "notifier" {
  function_name = "${local.name_prefix}-notifier"
  role          = aws_iam_role.notifier.arn

  runtime       = "python3.13"
  handler       = "notifier.handler"
  architectures = ["arm64"]
  timeout       = 10

  filename         = data.archive_file.notifier.output_path
  source_code_hash = data.archive_file.notifier.output_base64sha256

  environment {
    variables = {
      TOPIC_ARN = aws_sns_topic.alerts.arn
    }
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.notifier.name
  }

  depends_on = [aws_iam_role_policy.notifier]
}

# CloudWatch Logs がこの関数を呼び出すことを許可する。
# 呼び出し元を、自アカウントのアプリケーションのロググループに絞る。
resource "aws_lambda_permission" "logs" {
  statement_id   = "AllowCloudWatchLogs"
  action         = "lambda:InvokeFunction"
  function_name  = aws_lambda_function.notifier.function_name
  principal      = "logs.amazonaws.com"
  source_arn     = "${aws_cloudwatch_log_group.app.arn}:*"
  source_account = data.aws_caller_identity.current.account_id
}

# アプリケーションのロググループに、方式 1 と同じパターンのフィルターを付ける。
# 一致したログだけが通知用の関数に渡される。
# 関数やロールは呼ばれなければ料金がかからないため常に作り、
# 経路の入口であるこのフィルターだけを変数で切り替える。
resource "aws_cloudwatch_log_subscription_filter" "notifier" {
  count = var.enable_log_forwarding ? 1 : 0

  name            = "${local.name_prefix}-notifier"
  log_group_name  = aws_cloudwatch_log_group.app.name
  filter_pattern  = local.alert_filter_pattern
  destination_arn = aws_lambda_function.notifier.arn

  # フィルターの作成時に、Logs が関数を呼び出せるかが確認される。
  # 呼び出しの許可が先に存在するよう、順序を明示する。
  depends_on = [aws_lambda_permission.logs]
}
