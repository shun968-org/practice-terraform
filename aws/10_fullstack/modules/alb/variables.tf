variable "lambda_function_arn" {
  description = "ターゲットにする Lambda 関数の ARN"
  type        = string
}

variable "lambda_function_name" {
  description = "ターゲットにする Lambda 関数の名前(呼び出し権限の付与に使う)"
  type        = string
}

variable "name" {
  description = "各リソースの Name タグに付ける名前"
  type        = string
}

variable "subnet_ids" {
  description = "ALB を置くパブリックサブネットの ID(2 つ以上の AZ)"
  type        = list(string)
}

variable "vpc_id" {
  description = "ALB のセキュリティグループを作る VPC の ID"
  type        = string
}
