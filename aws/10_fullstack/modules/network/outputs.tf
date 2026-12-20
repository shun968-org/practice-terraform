output "public_subnet_ids" {
  description = "パブリックサブネットの ID のリスト"
  value       = [for subnet in aws_subnet.public : subnet.id]
}

output "vpc_id" {
  description = "VPC の ID"
  value       = aws_vpc.this.id
}
