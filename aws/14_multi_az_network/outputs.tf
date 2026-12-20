output "availability_zones" {
  description = "サブネットを作成した AZ の名前"
  value       = local.az_names
}

output "isolated_subnet_ids" {
  description = "isolated サブネットの ID(AZ 名ごと)"
  value       = { for az, subnet in aws_subnet.isolated : az => subnet.id }
}

output "nat_gateway_for_private_subnet" {
  description = "各 AZ の private サブネットが使う NAT Gateway の ID(AZ 名ごと)"
  value = {
    for az, nat_az in local.nat_az_for : az => aws_nat_gateway.this[nat_az].id
  }
}

output "nat_gateway_public_ips" {
  description = "NAT Gateway のパブリック IP アドレス(NAT Gateway を置いた AZ 名ごと)"
  value       = { for az, eip in aws_eip.nat : az => eip.public_ip }
}

output "private_route_table_ids" {
  description = "private サブネット用ルートテーブルの ID(AZ 名ごと)"
  value       = { for az, table in aws_route_table.private : az => table.id }
}

output "private_subnet_ids" {
  description = "private サブネットの ID(AZ 名ごと)"
  value       = { for az, subnet in aws_subnet.private : az => subnet.id }
}

output "public_subnet_ids" {
  description = "public サブネットの ID(AZ 名ごと)"
  value       = { for az, subnet in aws_subnet.public : az => subnet.id }
}

output "s3_endpoint_id" {
  description = "S3 のゲートウェイ型 VPC エンドポイントの ID"
  value       = aws_vpc_endpoint.s3.id
}

output "vpc_id" {
  description = "VPC の ID"
  value       = aws_vpc.this.id
}
