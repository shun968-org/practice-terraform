# 操作ごとに src/<操作名>/handler.py を zip に固める。
data "archive_file" "lambda" {
  for_each = local.operations

  type        = "zip"
  source_file = "${path.module}/src/${each.key}/handler.py"
  output_path = "${path.module}/build/${each.key}.zip"
}

resource "aws_cloudwatch_log_group" "lambda" {
  for_each = local.operations

  name              = "/aws/lambda/${local.name_prefix}-${each.key}"
  retention_in_days = var.log_retention_in_days
}

# 操作 1 つにつき関数を 1 つ作る。for_each で同じ定義を使い回している。
resource "aws_lambda_function" "op" {
  for_each = local.operations

  function_name = "${local.name_prefix}-${each.key}"
  role          = aws_iam_role.lambda[each.key].arn

  runtime       = "python3.13"
  handler       = "handler.handler"
  architectures = ["arm64"]
  timeout       = 10

  filename         = data.archive_file.lambda[each.key].output_path
  source_code_hash = data.archive_file.lambda[each.key].output_base64sha256

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.orders.name
    }
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.lambda[each.key].name
  }

  depends_on = [aws_iam_role_policy.lambda]
}
