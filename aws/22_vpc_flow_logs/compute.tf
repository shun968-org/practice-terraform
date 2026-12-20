# 通信を発生させるための EC2 である。create_instance = false で作らない。

# 最新の Amazon Linux 2023(arm64)の AMI ID を SSM の公開パラメータから引く。
data "aws_ssm_parameter" "al2023" {
  count = var.create_instance ? 1 : 0

  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

# ACCEPT と REJECT の両方を記録しやすいように、通す通信を最小限にする。
# - インバウンド: open_port だけを allowed_cidr から許可する。ほかは REJECT になる。
# - アウトバウンド: HTTPS(443)だけを許可する。ほかは REJECT になる。
# インラインの egress を書かないため、デフォルトの「すべて許可」は付かない。
resource "aws_security_group" "instance" {
  count = var.create_instance ? 1 : 0

  name_prefix = "${local.name}-instance-"
  description = "Traffic generator for VPC flow logs"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name}-instance"
  }
}

resource "aws_vpc_security_group_ingress_rule" "open_port" {
  count = var.create_instance ? 1 : 0

  security_group_id = aws_security_group.instance[0].id
  description       = "Web server port from the learner's PC"
  cidr_ipv4         = var.allowed_cidr
  ip_protocol       = "tcp"
  from_port         = var.open_port
  to_port           = var.open_port
}

# SSM Session Manager は、インスタンスから SSM のエンドポイントへの
# HTTPS(443)のアウトバウンドだけで動く。インバウンドの開放は不要である。
resource "aws_vpc_security_group_egress_rule" "https" {
  count = var.create_instance ? 1 : 0

  security_group_id = aws_security_group.instance[0].id
  description       = "HTTPS for SSM and test requests"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# SSH 鍵を使わず、SSM Session Manager で接続するためのロールである。
data "aws_iam_policy_document" "instance_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "instance" {
  count = var.create_instance ? 1 : 0

  name_prefix        = "${local.name}-instance-"
  assume_role_policy = data.aws_iam_policy_document.instance_assume_role.json
}

resource "aws_iam_role_policy_attachment" "instance_ssm" {
  count = var.create_instance ? 1 : 0

  role       = aws_iam_role.instance[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "instance" {
  count = var.create_instance ? 1 : 0

  name_prefix = "${local.name}-instance-"
  role        = aws_iam_role.instance[0].name
}

resource "aws_instance" "this" {
  count = var.create_instance ? 1 : 0

  # AMI ID は公開情報のため、plan で値が見えるように insecure_value を使う。
  ami                    = data.aws_ssm_parameter.al2023[0].insecure_value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.instance[0].id]
  iam_instance_profile   = aws_iam_instance_profile.instance[0].name

  # NAT Gateway がないため、パブリック IP を付けて IGW から直接外に出る。
  associate_public_ip_address = true

  # IMDSv2 を必須にする。
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  # open_port で待ち受ける小さな Web サーバを起動する。
  # 追加パッケージを入れずに済むよう、AMI に入っている python3 を使う。
  user_data = <<-EOT
    #!/bin/bash
    mkdir -p /var/www/practice
    echo "22_vpc_flow_logs" > /var/www/practice/index.html
    cat > /etc/systemd/system/practice-web.service <<'UNIT'
    [Unit]
    Description=Practice web server for VPC flow logs
    After=network-online.target

    [Service]
    WorkingDirectory=/var/www/practice
    ExecStart=/usr/bin/python3 -m http.server ${var.open_port}
    Restart=always

    [Install]
    WantedBy=multi-user.target
    UNIT
    systemctl daemon-reload
    systemctl enable --now practice-web.service
  EOT

  # user_data を変えたら作り直して反映する。
  user_data_replace_on_change = true

  # ロールに SSM の権限が付いてから起動し、SSM への登録を確実にする。
  depends_on = [aws_iam_role_policy_attachment.instance_ssm]

  tags = {
    Name = local.name
  }
}
