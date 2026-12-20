data "aws_iam_policy_document" "assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# 操作ごとに実行ロールを分け、必要な DynamoDB のアクションだけを許可する。
# トークンの確認に使う Cognito の GetUser は、アクセストークンで認証する
# API であり、IAM の権限を必要としない。
resource "aws_iam_role" "lambda" {
  for_each = local.operations

  name_prefix        = "practice-terraform-29-${each.key}-"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

data "aws_iam_policy_document" "lambda" {
  for_each = local.operations

  statement {
    sid    = "WriteLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["${aws_cloudwatch_log_group.lambda[each.key].arn}:*"]
  }

  # その操作に必要な DynamoDB のアクションだけを許可する。
  # health のようにテーブルを使わない操作では、この statement を作らない。
  dynamic "statement" {
    for_each = length(each.value.dynamodb_actions) > 0 ? [1] : []

    content {
      sid       = "AccessOrdersTable"
      effect    = "Allow"
      actions   = each.value.dynamodb_actions
      resources = [aws_dynamodb_table.orders.arn]
    }
  }
}

resource "aws_iam_role_policy" "lambda" {
  for_each = local.operations

  name   = "logs-and-orders-table"
  role   = aws_iam_role.lambda[each.key].id
  policy = data.aws_iam_policy_document.lambda[each.key].json
}
