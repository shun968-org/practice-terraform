# ALB 本体。internal = false でインターネット向けになる。
# 時間課金のため、演習が終わったらその日のうちに destroy する。
resource "aws_lb" "this" {
  name               = local.name
  load_balancer_type = "application"
  internal           = false
  security_groups    = [aws_security_group.alb.id]
  subnets            = aws_subnet.public[*].id

  # IGW へのルートができてから ALB を作り、ALB が消えてから IGW を消す。
  depends_on = [aws_route_table_association.public]
}

# ターゲットグループ: リクエストの転送先の集まりである。
# target_type = "lambda" の場合、port / protocol / vpc_id は指定しない。
resource "aws_lb_target_group" "lambda" {
  name        = local.name
  target_type = "lambda"
}

# ALB(のターゲットグループ)に、この関数を呼び出す権限を与える。
# source_arn で、呼び出し元をこのターゲットグループだけに限定する。
resource "aws_lambda_permission" "alb" {
  statement_id  = "AllowExecutionFromALB"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.this.function_name
  principal     = "elasticloadbalancing.amazonaws.com"
  source_arn    = aws_lb_target_group.lambda.arn
}

# ターゲットグループに Lambda 関数を登録する。
# 登録時に ELB が呼び出し権限を確認するため、権限が先に必要である。
# target_id は権限リソースを参照しておらず、Terraform は順序を推測できない。
# そのため depends_on で「権限 → 登録」の順序を明示する。
resource "aws_lb_target_group_attachment" "lambda" {
  target_group_arn = aws_lb_target_group.lambda.arn
  target_id        = aws_lambda_function.this.arn

  depends_on = [aws_lambda_permission.alb]
}

# リスナー: ALB が待ち受けるポートと、受けたリクエストの扱いを定義する。
# ここでは 80 番の HTTP をすべてターゲットグループに転送する。
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.lambda.arn
  }
}
