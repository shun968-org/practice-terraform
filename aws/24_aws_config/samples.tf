# ルールの評価結果(準拠と非準拠)を見るためのサンプルである。
# 非準拠のサンプルも実害が出ないように作る。
# - バケットは空で、パブリックアクセスは S3 の既定の設定でブロックされたままである。
# - セキュリティグループはどのインスタンスにも付けない。
#   VPC にはサブネットもインターネットゲートウェイもなく、外から到達できない。

# --- S3 バケット ---

# 準拠: バージョニングを有効にしたバケット
resource "aws_s3_bucket" "compliant" {
  bucket_prefix = "${local.name_prefix}-ok-"
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "compliant" {
  bucket = aws_s3_bucket.compliant.id

  versioning_configuration {
    status = "Enabled"
  }
}

# 非準拠: バージョニングを設定しないバケット
resource "aws_s3_bucket" "noncompliant" {
  bucket_prefix = "${local.name_prefix}-ng-"
  force_destroy = true
}

# enable_sample_versioning を true にすると作られ、バケットが準拠に変わる。
resource "aws_s3_bucket_versioning" "noncompliant" {
  count = var.enable_sample_versioning ? 1 : 0

  bucket = aws_s3_bucket.noncompliant.id

  versioning_configuration {
    status = "Enabled"
  }
}

# --- セキュリティグループ ---

# セキュリティグループを置くためだけの VPC である。VPC 自体に料金はかからない。
resource "aws_vpc" "sample" {
  cidr_block = "10.24.0.0/16"

  tags = {
    Name = local.name_prefix
  }
}

# 準拠: SSH の送信元を VPC 内に限定したセキュリティグループ
resource "aws_security_group" "compliant" {
  name        = "${local.name_prefix}-ok"
  description = "Compliant sample: SSH only from inside the VPC"
  vpc_id      = aws_vpc.sample.id

  tags = {
    Name = "${local.name_prefix}-ok"
  }
}

resource "aws_vpc_security_group_ingress_rule" "compliant_ssh" {
  security_group_id = aws_security_group.compliant.id
  description       = "SSH from inside the VPC"
  cidr_ipv4         = aws_vpc.sample.cidr_block
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

# 非準拠: SSH を sample_ssh_cidr(既定は 0.0.0.0/0)に開けたセキュリティグループ
resource "aws_security_group" "noncompliant" {
  name        = "${local.name_prefix}-ng"
  description = "Non-compliant sample: attached to nothing"
  vpc_id      = aws_vpc.sample.id

  tags = {
    Name = "${local.name_prefix}-ng"
  }
}

resource "aws_vpc_security_group_ingress_rule" "noncompliant_ssh" {
  security_group_id = aws_security_group.noncompliant.id
  description       = "SSH from sample_ssh_cidr"
  cidr_ipv4         = var.sample_ssh_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}
