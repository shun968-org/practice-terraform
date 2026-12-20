# DLQ 滞留: DLQ に 1 件でもメッセージがあれば ALARM にする。
resource "aws_cloudwatch_metric_alarm" "dlq_backlog" {
  alarm_name        = "${local.name_prefix}-dlq-backlog"
  alarm_description = "DLQ にメッセージが滞留している"

  namespace   = "AWS/SQS"
  metric_name = "ApproximateNumberOfMessagesVisible"
  dimensions = {
    QueueName = aws_sqs_queue.dlq.name
  }

  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 1
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0

  # データがない期間を「正常」とみなす。指定しないと INSUFFICIENT_DATA になる。
  treat_missing_data = "notBreaching"

  alarm_actions = local.alarm_topic_arns
  ok_actions    = local.alarm_topic_arns

  # トピックポリシーより先にアラームが発火すると発行に失敗するため、順序を明示する。
  depends_on = [aws_sns_topic_policy.alarms]
}

# Lambda エラー: 1 分間に 1 回でも関数がエラーになれば ALARM にする。
resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  alarm_name        = "${local.name_prefix}-lambda-errors"
  alarm_description = "コンシューマーの Lambda がエラーになった"

  namespace   = "AWS/Lambda"
  metric_name = "Errors"
  dimensions = {
    FunctionName = aws_lambda_function.consumer.function_name
  }

  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  alarm_actions = local.alarm_topic_arns
  ok_actions    = local.alarm_topic_arns

  depends_on = [aws_sns_topic_policy.alarms]
}

# ALB 5xx: このディレクトリは ALB を作らないため、変数で ALB が渡されたときだけ作る。
# count に 0 か 1 を渡すと、リソースを作るかどうかを条件で切り替えられる。
resource "aws_cloudwatch_metric_alarm" "alb_5xx" {
  count = var.alb_arn_suffix == null ? 0 : 1

  alarm_name        = "${local.name_prefix}-alb-5xx"
  alarm_description = "ALB が 5xx を返した"

  # HTTPCode_ELB_5XX_Count は ALB 自身が返した 5xx の数である。
  # ターゲットが返した 5xx は HTTPCode_Target_5XX_Count で別に数えられる。
  namespace   = "AWS/ApplicationELB"
  metric_name = "HTTPCode_ELB_5XX_Count"
  dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }

  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  treat_missing_data  = "notBreaching"

  alarm_actions = local.alarm_topic_arns
  ok_actions    = local.alarm_topic_arns

  depends_on = [aws_sns_topic_policy.alarms]
}
