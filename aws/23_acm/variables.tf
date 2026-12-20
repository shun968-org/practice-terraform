variable "domain_name" {
  description = "サイトに付ける FQDN(例: acm.example.com)。zone_name のゾーン内の名前にする"
  type        = string

  validation {
    condition = (
      var.domain_name == var.zone_name ||
      endswith(var.domain_name, ".${var.zone_name}")
    )
    error_message = "domain_name は zone_name と同じか、そのサブドメインにする。"
  }
}

variable "subject_alternative_names" {
  description = "証明書に追加する別名(SAN)。ワイルドカード(*.example.com)も指定できる"
  type        = list(string)
  default     = []

  validation {
    condition = alltrue([
      for name in var.subject_alternative_names :
      name == var.zone_name || endswith(name, ".${var.zone_name}")
    ])
    error_message = "subject_alternative_names は zone_name のゾーン内の名前にする。"
  }
}

variable "zone_name" {
  description = "Route 53 のパブリックホストゾーン名(例: example.com)。末尾のドットは付けない"
  type        = string
}
