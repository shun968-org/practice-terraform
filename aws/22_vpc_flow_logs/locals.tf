locals {
  name = "practice-terraform-22"

  # S3 向けフローログのカスタム書式である。
  # 前半はデフォルト書式(バージョン 2 の 14 フィールド)と同じ並びにし、
  # 後ろにバージョン 3 と 5 のフィールドを足して違いを比べやすくする。
  # Terraform の補間と区別するため、フィールドは `$${...}` と書く。
  s3_log_format = join(" ", [
    "$${version}",
    "$${account-id}",
    "$${interface-id}",
    "$${srcaddr}",
    "$${dstaddr}",
    "$${srcport}",
    "$${dstport}",
    "$${protocol}",
    "$${packets}",
    "$${bytes}",
    "$${start}",
    "$${end}",
    "$${action}",
    "$${log-status}",
    "$${vpc-id}",
    "$${subnet-id}",
    "$${instance-id}",
    "$${tcp-flags}",
    "$${pkt-srcaddr}",
    "$${pkt-dstaddr}",
    "$${flow-direction}",
    "$${traffic-path}",
  ])
}
