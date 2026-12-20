locals {
  name_prefix = "practice-terraform-12"

  # Lambda のタイムアウト(秒)。キューの可視性タイムアウトはこの値から決める。
  lambda_timeout = 5

  # アラームが状態を変えたときの通知先。ALARM と OK の両方で同じトピックに送る。
  alarm_topic_arns = [aws_sns_topic.alarms.arn]
}
