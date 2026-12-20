output "arn" {
  description = "ALB の ARN"
  value       = aws_lb.this.arn
}

output "dns_name" {
  description = "ALB の DNS 名(CloudFront のオリジンに指定する)"
  value       = aws_lb.this.dns_name
}

output "security_group_id" {
  description = "ALB のセキュリティグループの ID"
  value       = aws_security_group.this.id
}
