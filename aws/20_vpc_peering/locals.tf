locals {
  name = "practice-terraform-20"

  # 2 つの VPC の定義。ほぼ同じ構成を 2 回書かずに済むよう、map にまとめて
  # 各リソースで for_each する。
  # ピアリングする VPC 同士は CIDR が重なってはいけない(重なると作成に失敗する)。
  vpcs = {
    a = {
      cidr        = "10.20.0.0/16"
      subnet_cidr = "10.20.1.0/24"
    }
    b = {
      cidr        = "10.21.0.0/16"
      subnet_cidr = "10.21.1.0/24"
    }
  }

  # 「相手の VPC」を引くための対応表。
  # ルートとセキュリティグループで相手側の CIDR を参照するときに使う。
  peer_of = {
    a = "b"
    b = "a"
  }

  # 疎通確認用の HTTP サーバーが待ち受けるポート。
  http_port = 80
}
