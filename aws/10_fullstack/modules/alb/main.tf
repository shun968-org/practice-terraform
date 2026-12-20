# --- セキュリティグループ ---

# CloudFront がオリジンへの接続に使う IP アドレス範囲の一覧。
# AWS が管理しており、範囲が変わっても自動で追従する。
data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

resource "aws_security_group" "this" {
  name_prefix = "${var.name}-alb-"
  description = "Allow HTTP from CloudFront only"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.name}-alb"
  }

  # 名前を prefix にしているため、作り直しのときは新しい方を先に作れる。
  lifecycle {
    create_before_destroy = true
  }
}

# 0.0.0.0/0 ではなく CloudFront の範囲からだけ HTTP を受ける。
# これで ALB の DNS 名を直接たたいても接続できなくなる。
# ただし他人の CloudFront ディストリビューションからは届く点に注意する。
resource "aws_vpc_security_group_ingress_rule" "http_from_cloudfront" {
  security_group_id = aws_security_group.this.id
  description       = "HTTP from CloudFront origin-facing servers"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront.id
}

# アウトバウンドのルールは作らない。ALB は Lambda を AWS の API 経由で
# 呼び出すため、セキュリティグループの外向き通信を必要としない。

# --- ALB ---

# name を指定しないと、Terraform が一意な名前を自動で付ける。
# ALB の名前は 32 文字までと短いため、識別には Name タグを使う。
resource "aws_lb" "this" {
  load_balancer_type = "application"
  internal           = false
  security_groups    = [aws_security_group.this.id]
  subnets            = var.subnet_ids

  # 演習用なので destroy で消せるよう削除保護を無効にする。
  enable_deletion_protection = false

  tags = {
    Name = var.name
  }
}

# ターゲットが Lambda の場合、ポートやプロトコル、VPC は指定しない。
# ヘルスチェックは既定で無効であり、有効にすると確認のたびに Lambda が動く。
resource "aws_lb_target_group" "lambda" {
  target_type = "lambda"

  tags = {
    Name = "${var.name}-lambda"
  }
}

# ALB(のこのターゲットグループ)に、関数を呼び出す権限を与える。
resource "aws_lambda_permission" "alb" {
  statement_id  = "AllowInvokeFromAlb"
  action        = "lambda:InvokeFunction"
  function_name = var.lambda_function_name
  principal     = "elasticloadbalancing.amazonaws.com"
  source_arn    = aws_lb_target_group.lambda.arn
}

resource "aws_lb_target_group_attachment" "lambda" {
  target_group_arn = aws_lb_target_group.lambda.arn
  target_id        = var.lambda_function_arn

  # 権限がないとターゲットの登録に失敗するため、順序を明示する。
  depends_on = [aws_lambda_permission.alb]
}

# 証明書を持たないため、リスナーは HTTP だけにする。
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.lambda.arn
  }
}
