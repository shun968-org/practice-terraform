# エージェントに作らせず、Terraform で先に作る。
# 保持期間を Terraform で管理し、destroy で確実に消すためである。
resource "aws_cloudwatch_log_group" "ec2" {
  name              = local.ec2_log_group_name
  retention_in_days = var.log_retention_in_days
}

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
  name_prefix        = "${local.name}-instance-"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

# Session Manager で接続するための権限。SSH 鍵を使わない。
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# CloudWatch エージェントがログを送るための AWS 管理ポリシー。
# このポリシーは全リソースに対して logs:CreateLogGroup なども許可する。
# そのため、ロググループがないとエージェントが自分で作ってしまう。
# 先に Terraform で作り、エージェント設定に保持期間を書かないことで、
# ロググループの持ち主を Terraform にそろえている。
resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_instance_profile" "instance" {
  name_prefix = "${local.name}-instance-"
  role        = aws_iam_role.instance.name
}

# 最新の Amazon Linux 2023(arm64)の AMI ID を公開パラメータから取る。
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_instance" "app" {
  count = var.create_instance ? 1 : 0

  ami                    = data.aws_ssm_parameter.al2023.insecure_value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.instance.id]
  iam_instance_profile   = aws_iam_instance_profile.instance.name

  # NAT Gateway を置かない代わりに、パブリック IP で外に出る。
  associate_public_ip_address = true

  # IMDSv2 を必須にする。
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  # エージェントの設定ファイルを先に組み立て、ユーザーデータに埋め込む。
  user_data = templatefile("${path.module}/templates/user_data.sh.tftpl", {
    log_file           = local.ec2_log_file
    heartbeat_interval = var.heartbeat_interval_seconds
    agent_config = templatefile(
      "${path.module}/templates/cloudwatch_agent.json.tftpl",
      {
        log_file       = local.ec2_log_file
        log_group_name = aws_cloudwatch_log_group.ec2.name
      }
    )
  })

  # ユーザーデータは初回起動時にしか実行されないため、変更時は作り直す。
  user_data_replace_on_change = true

  tags = {
    Name = "${local.name}-app"
  }

  # 起動時に外へ出られること、権限が付いていることを保証する。
  # destroy では逆順になり、インスタンスがロググループより先に消える。
  # エージェントが消えたロググループを作り直すのを防ぐ。
  depends_on = [
    aws_route_table_association.public,
    aws_vpc_security_group_egress_rule.https,
    aws_iam_role_policy_attachment.ssm,
    aws_iam_role_policy_attachment.cloudwatch_agent,
  ]
}
