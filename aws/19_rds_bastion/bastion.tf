# Amazon Linux 2023 の最新 AMI の ID は、AWS が公開している SSM パラメータから引く。
# 標準の AL2023 AMI には SSM Agent が最初から入っている(minimal 版は使わない)。
# 公開パラメータは暗号化されていないため、insecure_value で plan に値を表示できる。
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

# --- インスタンスに渡す IAM ロール ---
# SSM Agent が Systems Manager と通信するための権限である。
# DB への権限は含まない。踏み台は通信を中継するだけである。

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "bastion" {
  name_prefix        = "${local.name}-bastion-"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy_attachment" "bastion_ssm" {
  role       = aws_iam_role.bastion.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# EC2 には IAM ロールを直接は付けられない。ロールを入れる「器」である
# インスタンスプロファイルを作り、それをインスタンスに付ける。
resource "aws_iam_instance_profile" "bastion" {
  name_prefix = "${local.name}-bastion-"
  role        = aws_iam_role.bastion.name
}

# --- 踏み台本体 ---
# count に 0 か 1 を渡すと、リソースを「作る / 作らない」で切り替えられる。
# bastion_enabled が false のとき count は 0 になり、インスタンスは存在しない。
# count を付けたリソースはリストになるため、aws_instance.bastion[0] のように参照する。
resource "aws_instance" "bastion" {
  count = var.bastion_enabled ? 1 : 0

  # AMI は apply のたびに最新を引くため、新しい AMI が出た後に apply すると
  # 踏み台は作り直される。使い捨ての踏み台なので、それで構わない。
  ami           = data.aws_ssm_parameter.al2023.insecure_value
  instance_type = var.bastion_instance_type

  iam_instance_profile   = aws_iam_instance_profile.bastion.name
  vpc_security_group_ids = [aws_security_group.bastion.id]

  # 既定ではパブリックサブネットに置き、パブリック IP で Systems Manager に出ていく。
  # VPC エンドポイントを使う場合は、隔離サブネットにパブリック IP なしで置く。
  subnet_id = (
    var.bastion_use_vpc_endpoints
    ? aws_subnet.isolated[0].id
    : aws_subnet.public.id
  )
  associate_public_ip_address = !var.bastion_use_vpc_endpoints

  # SSH 鍵(key_name)は指定しない。ログインもポートフォワードも Session Manager で行う。

  # IMDSv2 を必須にする。トークンなしでメタデータを読む IMDSv1 を無効にする。
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted = true
  }

  tags = {
    Name = "${local.name}-bastion"
  }

  # 起動直後に SSM Agent が Systems Manager に登録できるよう、
  # 権限と経路が先にそろっていることを保証する。
  depends_on = [
    aws_iam_role_policy_attachment.bastion_ssm,
    aws_route_table_association.public,
    aws_vpc_security_group_egress_rule.bastion_https,
    aws_vpc_security_group_ingress_rule.endpoints_from_bastion,
    aws_vpc_endpoint.ssm,
  ]
}
