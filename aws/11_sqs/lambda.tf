# src/consumer.py を zip にまとめる。build/ は .gitignore 済みである。
data "archive_file" "consumer" {
  type        = "zip"
  source_file = "${path.module}/src/consumer.py"
  output_path = "${path.module}/build/consumer.zip"
}

# Lambda サービスがこのロールを引き受けることを許可する信頼ポリシー。
data "aws_iam_policy_document" "assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "consumer" {
  name_prefix        = "${local.name_prefix}-consumer-"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

data "aws_iam_policy_document" "consumer" {
  # ログの書き込み先を、この関数のロググループだけに絞る。
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["${aws_cloudwatch_log_group.consumer.arn}:*"]
  }

  # イベントソースマッピングは、関数の実行ロールの権限でキューをポーリングする。
  # 受信、削除、属性取得の 3 つが必要である。
  statement {
    actions = [
      "sqs:ReceiveMessage",
      "sqs:DeleteMessage",
      "sqs:GetQueueAttributes",
    ]
    resources = [aws_sqs_queue.main.arn]
  }
}

resource "aws_iam_role_policy" "consumer" {
  name   = "consumer"
  role   = aws_iam_role.consumer.id
  policy = data.aws_iam_policy_document.consumer.json
}

# ロググループを Terraform で作り、保持期間を決めて destroy で消えるようにする。
# 作らない場合は Lambda が無期限保持のロググループを自動で作り、destroy 後も残る。
resource "aws_cloudwatch_log_group" "consumer" {
  name              = "/aws/lambda/${local.name_prefix}-consumer"
  retention_in_days = 7
}

resource "aws_lambda_function" "consumer" {
  function_name    = "${local.name_prefix}-consumer"
  role             = aws_iam_role.consumer.arn
  runtime          = "python3.13"
  handler          = "consumer.handler"
  filename         = data.archive_file.consumer.output_path
  source_code_hash = data.archive_file.consumer.output_base64sha256
  timeout          = local.lambda_timeout

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.consumer.name
  }
}

# イベントソースマッピング: Lambda サービスがキューをポーリングし、
# メッセージをまとめて(バッチで)関数に渡す。
resource "aws_lambda_event_source_mapping" "consumer" {
  event_source_arn = aws_sqs_queue.main.arn
  function_name    = aws_lambda_function.consumer.arn
  batch_size       = 10

  # 部分バッチ応答を有効にする。関数が失敗したメッセージの ID だけを返すと、
  # 成功したメッセージは削除され、失敗分だけがキューに残って再試行される。
  # 無効の場合は、1 件の失敗でバッチ全体が再試行される。
  function_response_types = ["ReportBatchItemFailures"]

  # ポーリング開始時に実行ロールの SQS 権限が必要なため、ポリシーを先に作る。
  depends_on = [aws_iam_role_policy.consumer]
}
