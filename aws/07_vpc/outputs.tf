output "availability_zones" {
  description = "サブネットを配置した AZ の名前の一覧"
  value       = aws_subnet.public[*].availability_zone
}

output "public_subnet_cidrs" {
  description = "cidrsubnet で計算したパブリックサブネットの CIDR の一覧"
  value       = aws_subnet.public[*].cidr_block
}

output "public_subnet_ids" {
  description = "パブリックサブネットの ID の一覧"
  value       = aws_subnet.public[*].id
}

output "security_group_id" {
  description = "作成したセキュリティグループの ID"
  value       = aws_security_group.web.id
}

output "vpc_id" {
  description = "作成した VPC の ID"
  value       = aws_vpc.this.id
}
