data "aws_default_tags" "current" {}

# Amazon Linux 2023 の最新 AMI の ID は、AWS が公開している SSM パラメータから引く。
# AMI ID を直接書くと、リージョンごとに違ううえにすぐ古くなる。
# 公開パラメータは暗号化されていないため、insecure_value で plan に値を表示できる。
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

# --- Session Manager 用の IAM ロール ---
# SSH 鍵と 22 番ポートの代わりに、インスタンス上の SSM Agent が
# Systems Manager へ接続しに行く。そのための権限をインスタンスに渡す。

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "instance" {
  name_prefix        = "${local.name}-"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "instance" {
  name_prefix = "${local.name}-"
  role        = aws_iam_role.instance.name
}

# --- 起動テンプレート ---
# 「どんなインスタンスを起動するか」を定義する。台数や AZ はここでは決めない。

resource "aws_launch_template" "this" {
  name_prefix   = "${local.name}-"
  image_id      = data.aws_ssm_parameter.al2023.insecure_value
  instance_type = var.instance_type

  vpc_security_group_ids = [aws_security_group.instance.id]

  # 起動時に Web サーバーを入れ、自分の AZ とインスタンス ID を返すページを作る。
  user_data = filebase64("${path.module}/user_data.sh")

  iam_instance_profile {
    arn = aws_iam_instance_profile.instance.arn
  }

  # IMDSv2 を必須にする。トークンなしでメタデータを読む IMDSv1 を無効にする。
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }
}

# --- Auto Scaling Group ---
# 「何台を、どのサブネット(AZ)に置き、何をもって健全とみなすか」を定義する。

resource "aws_autoscaling_group" "this" {
  name_prefix = "${local.name}-"

  # 複数の AZ のサブネットを渡すと、インスタンスを AZ 間で均等に配置する。
  vpc_zone_identifier = [for subnet in aws_subnet.public : subnet.id]

  # 台数を固定する。減ったら同じ数まで自動で補充される。
  min_size         = var.instance_count
  max_size         = var.instance_count
  desired_capacity = var.instance_count

  target_group_arns = [aws_lb_target_group.this.arn]

  # デフォルトの EC2 ヘルスチェックは「インスタンスが動いているか」しか見ない。
  # ELB にすると、ALB のヘルスチェックに落ちたインスタンスも置き換えられる。
  health_check_type = "ELB"

  # 起動直後は user data の実行中でヘルスチェックに応答できない。
  # その間に unhealthy と判定して置き換えないよう、猶予時間を取る。
  health_check_grace_period = 120

  launch_template {
    id      = aws_launch_template.this.id
    version = aws_launch_template.this.latest_version
  }

  # 起動するインスタンスに付けるタグ。map から tag ブロックを繰り返し生成する。
  dynamic "tag" {
    for_each = local.instance_tags

    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }

  # インスタンスが外へ出る経路と、ターゲットグループを使うリスナーが
  # できてから起動させる。
  depends_on = [
    aws_lb_listener.http,
    aws_route.public_internet,
    aws_route_table_association.public,
  ]
}
