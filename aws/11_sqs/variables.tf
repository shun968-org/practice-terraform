variable "max_receive_count" {
  description = "メッセージを DLQ に移すまでに受信を許す回数"
  type        = number
  default     = 3
}
