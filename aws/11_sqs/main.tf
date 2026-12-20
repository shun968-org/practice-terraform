# 処理に失敗し続けたメッセージの退避先(デッドレターキュー)。
# 調査する時間を確保するため、保持期間を上限の 14 日にする。
resource "aws_sqs_queue" "dlq" {
  name                      = "${local.name_prefix}-dlq"
  message_retention_seconds = 1209600
}

# メインのキュー。Lambda がここからメッセージを取り出して処理する。
resource "aws_sqs_queue" "main" {
  name = "${local.name_prefix}-main"

  # 可視性タイムアウトは、受信されたメッセージがほかの受信者から隠れる時間である。
  # Lambda の処理中にメッセージが再配信されないよう、Lambda のタイムアウトより
  # 長くする必要がある。AWS はリトライの余裕を見て 6 倍以上を推奨している。
  visibility_timeout_seconds = local.lambda_timeout * 6

  # redrive ポリシー: maxReceiveCount 回受信しても削除されなかったメッセージを
  # DLQ に移す。値は JSON 文字列で渡すため jsonencode を使う。
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = var.max_receive_count
  })
}

# redrive 許可ポリシー: この DLQ を退避先に指定できるキューをメインキューだけに絞る。
# メインキューが DLQ を参照し、こちらはメインキューを参照するため、
# キュー本体とは別のリソースに分かれている(循環参照を避けられる)。
resource "aws_sqs_queue_redrive_allow_policy" "dlq" {
  queue_url = aws_sqs_queue.dlq.id

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.main.arn]
  })
}
