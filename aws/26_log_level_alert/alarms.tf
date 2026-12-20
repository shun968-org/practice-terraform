# 方式 1: メトリクスフィルターでログの件数をメトリクスにし、アラームで監視する。

# しきい値レベル以上のログを数えるフィルター。
# パターンは locals.tf で min_level から組み立てている。
resource "aws_cloudwatch_log_metric_filter" "alert" {
  name           = "${local.name_prefix}-alert-level"
  log_group_name = aws_cloudwatch_log_group.app.name
  pattern        = local.alert_filter_pattern

  metric_transformation {
    namespace = local.metric_namespace
    name      = local.alert_metric_name
    unit      = "Count"

    # パターンに一致したログ 1 件につき 1 を発行する。
    value = "1"

    # ログは届いたが一致するものがなかった 1 分間には 0 を発行する。
    # これがないと、エラーがない間はデータポイントが 1 つもないメトリクスになる。
    # ログが 1 件も届かなかった 1 分間には、この指定があっても何も発行されない。
    default_value = "0"
  }
}

# 最も重いレベル(CRITICAL)だけを数えるフィルター。扱いを分けるために別に作る。
resource "aws_cloudwatch_log_metric_filter" "critical" {
  name           = "${local.name_prefix}-critical"
  log_group_name = aws_cloudwatch_log_group.app.name
  pattern        = local.critical_filter_pattern

  metric_transformation {
    namespace     = local.metric_namespace
    name          = local.critical_metric_name
    unit          = "Count"
    value         = "1"
    default_value = "0"
  }
}

# しきい値レベル以上: 1 期間の件数が alarm_threshold 以上なら ALARM にする。
# 単発のエラーでは通知せず、まとまって出たときだけ通知するための設定である。
resource "aws_cloudwatch_metric_alarm" "alert_count" {
  alarm_name        = "${local.name_prefix}-alert-level-count"
  alarm_description = "${var.min_level} 以上のログが ${var.alarm_period} 秒間に ${var.alarm_threshold} 件以上出た"

  namespace   = local.metric_namespace
  metric_name = local.alert_metric_name

  # フィルターは一致 1 件ごとに 1 を発行するため、Sum が期間内の件数になる。
  statistic = "Sum"
  period    = var.alarm_period

  # 直近 1 期間だけで判定する。増やすと「N 期間続けて超えたら」になり、
  # 通知は遅くなるが一時的な増加では鳴らなくなる。
  evaluation_periods  = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = var.alarm_threshold

  # ログが 1 件も届かない期間はデータポイントがない(欠落)。
  # 欠落を「正常」とみなすことで、アプリが静かな間は OK になり、
  # エラーが止まった後も OK に戻れる。既定の missing のままだと、
  # データがない間は INSUFFICIENT_DATA になる。
  # 欠落があるとき、CloudWatch は評価期間より広い範囲から実データを探す。
  # そのため OK に戻るのは、違反したデータポイントがその範囲から外れた後になる。
  # 期間を短くするほど早く戻る。
  treat_missing_data = "notBreaching"

  alarm_actions = local.alarm_topic_arns
  ok_actions    = local.alarm_topic_arns

  # トピックポリシーより先にアラームが発火すると発行に失敗するため、順序を明示する。
  # フィルターとは名前空間とメトリクス名の文字列でつながるだけで参照がないため、
  # フィルターも依存先に加え、メトリクスの発行元が先にある状態にする。
  depends_on = [
    aws_sns_topic_policy.alerts,
    aws_cloudwatch_log_metric_filter.alert,
  ]
}

# CRITICAL: 1 件でも出たらすぐ ALARM にする。
resource "aws_cloudwatch_metric_alarm" "critical" {
  alarm_name        = "${local.name_prefix}-critical"
  alarm_description = "${local.critical_level} のログが 1 件以上出た"

  namespace   = local.metric_namespace
  metric_name = local.critical_metric_name

  # 最短で気づけるよう、期間は標準解像度で最も短い 60 秒に固定する。
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "notBreaching"

  alarm_actions = local.alarm_topic_arns
  ok_actions    = local.alarm_topic_arns

  depends_on = [
    aws_sns_topic_policy.alerts,
    aws_cloudwatch_log_metric_filter.critical,
  ]
}
