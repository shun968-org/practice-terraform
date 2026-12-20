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

# 操作ごとに実行ロールを分ける。関数を単機能に分ける利点の 1 つで、
# 一覧の関数は Scan だけ、登録の関数は PutItem だけ、のように権限を絞れる。
resource "aws_iam_role" "lambda" {
  for_each = local.operations

  name_prefix        = "practice-terraform-28-${each.key}-"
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
  statement {
    sid       = "AccessOrdersTable"
    effect    = "Allow"
    actions   = each.value.dynamodb_actions
    resources = [aws_dynamodb_table.orders.arn]
  }
}

resource "aws_iam_role_policy" "lambda" {
  for_each = local.operations

  name   = "logs-and-orders-table"
  role   = aws_iam_role.lambda[each.key].id
  policy = data.aws_iam_policy_document.lambda[each.key].json
}
