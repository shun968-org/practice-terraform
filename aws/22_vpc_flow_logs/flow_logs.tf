data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# ---------------------------------------------------------------------------
# 出力先 1: CloudWatch Logs
# ---------------------------------------------------------------------------

# ロググループを Terraform で明示的に作る。
# フローログに作らせると保持期間が無期限になり、destroy でも消えないためである。
resource "aws_cloudwatch_log_group" "flow_logs" {
  count = var.enable_cloudwatch_logs ? 1 : 0

  name              = "/practice-terraform/22_vpc_flow_logs"
  retention_in_days = 1
}

# フローログのサービス(vpc-flow-logs.amazonaws.com)が引き受けるロールである。
# 条件キーで「このアカウントのフローログから」の引き受けだけに絞り、
# 混乱した代理(confused deputy)を防ぐ。
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    # フローログの ID は作成後に決まるため、ID の部分はワイルドカードにする。
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "arn:aws:ec2:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*",
      ]
    }
  }
}

resource "aws_iam_role" "flow_logs" {
  count = var.enable_cloudwatch_logs ? 1 : 0

  name_prefix        = "${local.name}-flow-logs-"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
}

# 公式ドキュメントの例は 5 つのアクションを Resource "*" で許可している。
# ここではロググループを Terraform が作るため logs:CreateLogGroup を外し、
# 書き込みに使うアクションをこの演習のロググループだけに絞る。
data "aws_iam_policy_document" "flow_logs" {
  count = var.enable_cloudwatch_logs ? 1 : 0

  statement {
    sid    = "WriteToLogGroup"
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:DescribeLogStreams",
      "logs:PutLogEvents",
    ]

    # ログストリームはロググループの ARN の後ろに付くため `:*` を足す。
    resources = ["${aws_cloudwatch_log_group.flow_logs[0].arn}:*"]
  }

  # DescribeLogGroups は特定のロググループに絞れないため "*" にする。
  statement {
    sid       = "DescribeLogGroups"
    effect    = "Allow"
    actions   = ["logs:DescribeLogGroups"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  count = var.enable_cloudwatch_logs ? 1 : 0

  name   = "write-flow-logs"
  role   = aws_iam_role.flow_logs[0].id
  policy = data.aws_iam_policy_document.flow_logs[0].json
}

# VPC 全体を対象にしたフローログである(サブネット単位、ENI 単位でも作れる)。
# log_format を指定しないのでデフォルト書式になる。
# デフォルト書式は CloudWatch Logs Insights がフィールドを自動で認識する。
resource "aws_flow_log" "cloudwatch" {
  count = var.enable_cloudwatch_logs ? 1 : 0

  vpc_id                   = aws_vpc.this.id
  traffic_type             = var.traffic_type
  max_aggregation_interval = var.max_aggregation_interval

  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.flow_logs[0].arn
  iam_role_arn         = aws_iam_role.flow_logs[0].arn

  # ロールにポリシーが付く前に作ると、最初の配信が権限不足で失敗する。
  depends_on = [aws_iam_role_policy.flow_logs]

  tags = {
    Name = "${local.name}-cloudwatch"
  }
}

# ---------------------------------------------------------------------------
# 出力先 2: S3
# ---------------------------------------------------------------------------

resource "aws_s3_bucket" "flow_logs" {
  count = var.enable_s3 ? 1 : 0

  bucket_prefix = "${local.name}-"

  # 練習用のため、ログが残っていても destroy で消せるようにする。
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "flow_logs" {
  count = var.enable_s3 ? 1 : 0

  bucket = aws_s3_bucket.flow_logs[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 への配信は IAM ロールを使わず、ログ配信サービス
# (delivery.logs.amazonaws.com)をバケットポリシーで許可する。
# 作成者にバケットポリシーの読み書き権限があれば AWS が同じ内容を自動で付けるが、
# 何が許可されるかを読めるように Terraform で明示する。
data "aws_iam_policy_document" "flow_logs_bucket" {
  count = var.enable_s3 ? 1 : 0

  statement {
    sid     = "AWSLogDeliveryWrite"
    effect  = "Allow"
    actions = ["s3:PutObject"]

    resources = [
      "${aws_s3_bucket.flow_logs[0].arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*",
    ]

    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "arn:aws:logs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:*",
      ]
    }
  }

  statement {
    sid       = "AWSLogDeliveryAclCheck"
    effect    = "Allow"
    actions   = ["s3:GetBucketAcl"]
    resources = [aws_s3_bucket.flow_logs[0].arn]

    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "arn:aws:logs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:*",
      ]
    }
  }
}

resource "aws_s3_bucket_policy" "flow_logs" {
  count = var.enable_s3 ? 1 : 0

  bucket = aws_s3_bucket.flow_logs[0].id
  policy = data.aws_iam_policy_document.flow_logs_bucket[0].json

  depends_on = [aws_s3_bucket_public_access_block.flow_logs]
}

# 同じ VPC に 2 つ目のフローログを作り、S3 にはカスタム書式で出力する。
# 書式や出力先は作成後に変更できないため、変えると作り直しになる。
resource "aws_flow_log" "s3" {
  count = var.enable_s3 ? 1 : 0

  vpc_id                   = aws_vpc.this.id
  traffic_type             = var.traffic_type
  max_aggregation_interval = var.max_aggregation_interval

  log_destination_type = "s3"
  log_destination      = aws_s3_bucket.flow_logs[0].arn
  log_format           = local.s3_log_format

  # S3 向けだけに指定できる。ここではデフォルト値を明示している。
  destination_options {
    file_format                = "plain-text"
    hive_compatible_partitions = false
    per_hour_partition         = false
  }

  # バケットポリシーより先に作ると、AWS が自動でポリシーを付けてしまい
  # Terraform の定義と競合するため、順序を固定する。
  depends_on = [aws_s3_bucket_policy.flow_logs]

  tags = {
    Name = "${local.name}-s3"
  }
}
