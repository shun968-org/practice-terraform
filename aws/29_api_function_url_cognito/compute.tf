# 操作ごとに zip を作る。中身は src/<操作名>/handler.py である。
# トークンを確かめる操作には、共通の src/common/auth.py も同じ zip に入れる。
data "archive_file" "lambda" {
  for_each = local.operations

  type        = "zip"
  output_path = "${path.module}/build/${each.key}.zip"

  source {
    content  = file("${path.module}/src/${each.key}/handler.py")
    filename = "handler.py"
  }

  dynamic "source" {
    for_each = each.value.requires_auth ? [1] : []

    content {
      content  = file("${path.module}/src/common/auth.py")
      filename = "auth.py"
    }
  }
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

# 関数 URL は関数 1 つにつき 1 つである。認証タイプを AWS_IAM にし、
# 署名のないリクエストを拒否する。URL を知っていても直接は呼び出せない。
# ここでの AWS_IAM は「CloudFront を通ったか」の確認であり、
# 「利用者がログインしているか」の確認ではない。後者は関数の中で行う。
resource "aws_lambda_function_url" "op" {
  for_each = local.operations

  function_name      = aws_lambda_function.op[each.key].function_name
  authorization_type = "AWS_IAM"
}

# CloudFront のサービスプリンシパルに、このディストリビューションからの
# 呼び出しだけを許可する。S3 のバケットポリシーと同じ考え方である。
# 関数 URL 経由の呼び出しには、次の 2 つのアクションの両方が必要である。
resource "aws_lambda_permission" "cloudfront_invoke_url" {
  for_each = local.operations

  statement_id           = "AllowCloudFrontInvokeFunctionUrl"
  action                 = "lambda:InvokeFunctionUrl"
  function_name          = aws_lambda_function.op[each.key].function_name
  principal              = "cloudfront.amazonaws.com"
  source_arn             = aws_cloudfront_distribution.site.arn
  function_url_auth_type = "AWS_IAM"
}

resource "aws_lambda_permission" "cloudfront_invoke_function" {
  for_each = local.operations

  statement_id  = "AllowCloudFrontInvokeFunction"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.op[each.key].function_name
  principal     = "cloudfront.amazonaws.com"
  source_arn    = aws_cloudfront_distribution.site.arn
}
