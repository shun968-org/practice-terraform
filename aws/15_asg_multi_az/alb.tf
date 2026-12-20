resource "aws_lb" "this" {
  name               = local.name
  load_balancer_type = "application"
  internal           = false
  security_groups    = [aws_security_group.alb.id]
  subnets            = [for subnet in aws_subnet.public : subnet.id]

  # ゾーンシフト(ARC zonal shift)はデフォルトで無効であり、
  # ロードバランサーごとに有効にしておかないと開始できない。
  enable_zonal_shift = true

  # 演習用なので destroy で消せるようにする。
  enable_deletion_protection = false
}

resource "aws_lb_target_group" "this" {
  # name は 32 文字まで、name_prefix は 6 文字までの制限がある。
  name_prefix = "pt15-"
  vpc_id      = aws_vpc.this.id
  target_type = "instance"
  protocol    = "HTTP"
  port        = 80

  # 登録解除時に処理中のリクエストを待つ時間。デフォルトの 300 秒は演習には長い。
  deregistration_delay = 30

  # ALB がインスタンスの生死を判定する条件。
  # 10 秒おきに GET / を送り、2 回続けて成功で healthy、2 回続けて失敗で unhealthy とする。
  health_check {
    path                = "/"
    matcher             = "200"
    interval            = 10
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  protocol          = "HTTP"
  port              = 80

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }
}
