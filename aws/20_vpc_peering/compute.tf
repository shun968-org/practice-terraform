# 最新の Amazon Linux 2023 の AMI ID を SSM の公開パラメータから引く。
# AMI ID を直接書くと古くなるためである。標準の AMI には SSM Agent が入っている。
# arm64 の AMI のため、インスタンスタイプは Graviton(t4g など)にする。
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

data "aws_iam_policy_document" "assume_ec2" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# Session Manager で接続するためのロール。2 台で共用する。
# IAM は無料のため、create_instances = false のときも残す。
resource "aws_iam_role" "instance" {
  name_prefix        = "${local.name}-"
  assume_role_policy = data.aws_iam_policy_document.assume_ec2.json
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "instance" {
  name_prefix = "${local.name}-"
  role        = aws_iam_role.instance.name
}

# 疎通確認用の EC2 を VPC ごとに 1 台置く。
# create_instances = false にすると for_each が空の map になり、EC2 だけが消える。
resource "aws_instance" "this" {
  for_each = var.create_instances ? local.vpcs : {}

  ami                  = data.aws_ssm_parameter.al2023.insecure_value
  instance_type        = var.instance_type
  subnet_id            = aws_subnet.public[each.key].id
  iam_instance_profile = aws_iam_instance_profile.instance.name

  vpc_security_group_ids = [aws_security_group.instance[each.key].id]

  # SSM のエンドポイントへインターネット経由で出るためにパブリック IP を付ける。
  # インバウンドはセキュリティグループで相手 VPC からしか許可していないため、
  # パブリック IP があってもインターネットからは到達できない。
  associate_public_ip_address = true

  # IMDSv2 を必須にする。
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  # curl での確認用に、どの VPC のインスタンスかを返す HTTP サーバーを起動する。
  # python3 は Amazon Linux 2023 に最初から入っているため、パッケージの追加は不要である。
  user_data = <<-EOT
    #!/bin/bash
    mkdir -p /srv/www
    echo "hello from vpc ${each.key}" > /srv/www/index.html
    cat > /etc/systemd/system/practice-http.service <<'UNIT'
    [Unit]
    Description=Practice HTTP server
    After=network-online.target

    [Service]
    ExecStart=/usr/bin/python3 -m http.server ${local.http_port} --directory /srv/www
    Restart=always

    [Install]
    WantedBy=multi-user.target
    UNIT
    systemctl daemon-reload
    systemctl enable --now practice-http.service
  EOT

  user_data_replace_on_change = true

  tags = {
    Name = "${local.name}-${each.key}"
  }

  # インターネットへのルートと SSM の権限ができてから起動する。
  # 先に起動すると、SSM Agent の初回登録が失敗して接続できるまで時間がかかる。
  depends_on = [
    aws_route.internet,
    aws_route_table_association.public,
    aws_iam_role_policy_attachment.ssm,
  ]
}
