data "aws_region" "current" {}

# S3 のゲートウェイ型 VPC エンドポイント。
# 指定したルートテーブルに S3 宛ての経路(プレフィックスリスト)が追加され、
# NAT Gateway を通らずに S3 へ届くようになる。
# ゲートウェイ型は無料で、AZ にも属さない。
# isolated 層からも S3 にだけは届くようになる。
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"

  route_table_ids = concat(
    [for route_table in aws_route_table.private : route_table.id],
    [aws_route_table.isolated.id],
  )

  tags = {
    Name = "${local.name}-s3"
  }
}
