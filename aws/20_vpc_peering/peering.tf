# VPC a が requester(依頼側)、VPC b が accepter(承認側)になる。
# 同じアカウント・同じリージョンのため、auto_accept = true で承認まで 1 リソースで済む。
# 別アカウントや別リージョンの場合は auto_accept を使えず、承認側で
# aws_vpc_peering_connection_accepter を別に定義する(README を参照)。
resource "aws_vpc_peering_connection" "this" {
  vpc_id      = aws_vpc.this["a"].id
  peer_vpc_id = aws_vpc.this["b"].id
  auto_accept = true

  # 相手 VPC のインスタンスのパブリック DNS 名を引いたときに、
  # パブリック IP ではなくプライベート IP を返すようにする。
  # 依頼側・承認側のそれぞれで有効にする。
  requester {
    allow_remote_vpc_dns_resolution = true
  }

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  tags = {
    Name = "${local.name}-a-to-b"
  }
}

# ピアリング接続を作っただけでは通信できない。
# 両方の VPC のルートテーブルに「相手の CIDR はピアリング接続へ」というルートが要る。
# 片方向だけだと、行きのパケットは届いても戻りのパケットが返ってこない。
resource "aws_route" "peer" {
  for_each = local.vpcs

  route_table_id            = aws_route_table.public[each.key].id
  destination_cidr_block    = local.vpcs[local.peer_of[each.key]].cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.this.id
}
