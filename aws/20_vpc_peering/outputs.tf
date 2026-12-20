output "instance_ids" {
  description = "疎通確認用の EC2 のインスタンス ID(VPC のキーごと)。Session Manager の接続先に使う"
  value       = { for key, instance in aws_instance.this : key => instance.id }
}

output "instance_private_ips" {
  description = "疎通確認用の EC2 のプライベート IP(VPC のキーごと)。ping / curl の宛先に使う"
  value       = { for key, instance in aws_instance.this : key => instance.private_ip }
}

output "instance_public_dns" {
  description = "疎通確認用の EC2 のパブリック DNS 名(VPC のキーごと)。DNS 解決オプションの確認に使う"
  value       = { for key, instance in aws_instance.this : key => instance.public_dns }
}

output "vpc_cidrs" {
  description = "各 VPC の CIDR(VPC のキーごと)"
  value       = { for key, vpc in aws_vpc.this : key => vpc.cidr_block }
}

output "vpc_peering_connection_id" {
  description = "VPC ピアリング接続の ID"
  value       = aws_vpc_peering_connection.this.id
}
