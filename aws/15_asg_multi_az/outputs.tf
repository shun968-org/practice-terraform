output "alb_arn" {
  description = "ALB の ARN。ゾーンシフトの対象として指定する"
  value       = aws_lb.this.arn
}

output "alb_dns_name" {
  description = "ALB の DNS 名"
  value       = aws_lb.this.dns_name
}

output "asg_name" {
  description = "Auto Scaling Group の名前"
  value       = aws_autoscaling_group.this.name
}

output "availability_zone_ids" {
  description = "AZ 名と AZ ID の対応。ゾーンシフトでは AZ ID を指定する"
  value       = local.az_ids
}

output "target_group_arn" {
  description = "ターゲットグループの ARN"
  value       = aws_lb_target_group.this.arn
}

output "url" {
  description = "ALB の URL"
  value       = "http://${aws_lb.this.dns_name}/"
}
