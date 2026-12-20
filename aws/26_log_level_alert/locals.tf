locals {
  name_prefix = "practice-terraform-26"

  # ログレベルを軽い順に並べたリスト。並び順が「どちらが重いか」を表す。
  # src/app.py の LEVELS と同じ内容にしておく。
  log_levels = ["DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"]

  # 「min_level 以上」のレベルを取り出す。
  # index() で min_level の位置を調べ、slice() でそこから末尾までを切り出す。
  # 例: min_level = "ERROR" なら ["ERROR", "CRITICAL"] になる。
  alert_levels = slice(
    local.log_levels,
    index(local.log_levels, var.min_level),
    length(local.log_levels),
  )

  # 1 件で即時に通知するレベル。リストの末尾(最も重いレベル)を使う。
  critical_level = local.log_levels[length(local.log_levels) - 1]

  # フィルターパターンを組み立てる。
  # formatlist() でレベルごとの条件式を作り、join() で OR(||)でつなぐ。
  # 例: { $.level = "ERROR" || $.level = "CRITICAL" }
  # JSON 形式のパターンは全体を { } で囲み、$.level で JSON の level キーを指す。
  alert_filter_pattern = format(
    "{ %s }",
    join(" || ", formatlist("$.level = \"%s\"", local.alert_levels)),
  )

  critical_filter_pattern = format("{ $.level = \"%s\" }", local.critical_level)

  # メトリクスフィルターが発行するカスタムメトリクスの名前空間と名前。
  # フィルターとアラームの両方から参照するため、ここで 1 回だけ定義する。
  metric_namespace     = "PracticeTerraform/26LogLevelAlert"
  alert_metric_name    = "AlertLevelLogCount"
  critical_metric_name = "CriticalLogCount"

  # アラームが状態を変えたときの通知先。ALARM と OK の両方で同じトピックに送る。
  alarm_topic_arns = [aws_sns_topic.alerts.arn]
}
