# HTTP API。REST API より機能は少ないが、料金が安く設定も少ない。
resource "aws_apigatewayv2_api" "this" {
  name          = "${local.name_prefix}-orders"
  protocol_type = "HTTP"
}

# 統合は「リクエストをどこに渡すか」の定義である。操作ごとの関数に 1 つずつ作る。
# AWS_PROXY は、リクエストをそのまま Lambda に渡し、応答もそのまま返す方式である。
resource "aws_apigatewayv2_integration" "op" {
  for_each = local.operations

  api_id                 = aws_apigatewayv2_api.this.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.op[each.key].invoke_arn
  payload_format_version = "2.0"
}

# ルートは「どのメソッドとパスを、どの統合に渡すか」の定義である。
# 同じ /api/orders でも、GET と POST を別の関数に送り分けられる。
# パスしか見ない CloudFront にはできない部分である。
# {id} の部分は API Gateway が取り出し、pathParameters として関数に渡す。
resource "aws_apigatewayv2_route" "op" {
  for_each = local.operations

  api_id    = aws_apigatewayv2_api.this.id
  route_key = each.value.route_key
  target    = "integrations/${aws_apigatewayv2_integration.op[each.key].id}"
}

# $default ステージは、URL にステージ名が入らない特別なステージである。
# auto_deploy により、ルートの変更が自動で反映される。
# throttling_* で API 全体の流量に上限を付ける。これも API Gateway の機能である。
resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.this.id
  name        = "$default"
  auto_deploy = true

  default_route_settings {
    throttling_burst_limit = 20
    throttling_rate_limit  = 10
  }
}

# API Gateway が関数を呼び出すことを、関数のリソースベースポリシーで許可する。
# source_arn で、この API からの呼び出しだけに絞る。
resource "aws_lambda_permission" "apigateway" {
  for_each = local.operations

  statement_id  = "AllowApiGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.op[each.key].function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.this.execution_arn}/*/*"
}
