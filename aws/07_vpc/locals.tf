locals {
  # セキュリティグループで開けるポート。for_each で 1 件ずつルールにする。
  # キー(http / https)がリソースのアドレスの一部になる。
  ingress_ports = {
    http  = 80
    https = 443
  }

  name = "practice-terraform-07"
}
