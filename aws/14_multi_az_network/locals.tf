locals {
  name = "practice-terraform-14"

  # AZ 名をキー、連番を値にした map を作る。
  # 例: { "ap-northeast-1a" = 0, "ap-northeast-1c" = 1 }
  # for_each のキーが AZ 名になるので、リソースのアドレスが
  # aws_subnet.public["ap-northeast-1a"] のように読みやすくなり、
  # count と違って途中の AZ を抜いてもほかの AZ のリソースが作り直されない。
  az_names = slice(
    data.aws_availability_zones.available.names, 0, var.az_count
  )
  azs = { for index, name in local.az_names : name => index }

  # 層ごとに /20 を 4 つ分ずつ確保する(余りは AZ を増やすときの予備)。
  # こうしておくと、az_count を 2 から 3 に増やしても既存の CIDR が変わらない。
  # public: 0〜3、private: 4〜7、isolated: 8〜11
  subnet_offsets = {
    public   = 0
    private  = 4
    isolated = 8
  }

  # NAT Gateway を置く AZ。切り替えはこの 1 か所だけで決める。
  # single のときは先頭の AZ だけ、per_az のときはすべての AZ に置く。
  nat_azs = {
    for name, index in local.azs : name => index
    if var.nat_gateway_mode == "per_az" || index == 0
  }

  # 各 AZ の private サブネットが、どの AZ の NAT Gateway を使うかの対応表。
  # single のときは全 AZ が先頭の AZ の NAT Gateway を指す。
  nat_az_for = {
    for name, index in local.azs :
    name => var.nat_gateway_mode == "per_az" ? name : local.az_names[0]
  }
}
