# network

VPC と、複数 AZ のパブリックサブネットを作る。
ALB を置くための最小構成であり、プライベートサブネットと NAT Gateway は作らない。

## 入力

- `name`: 各リソースの Name タグに付ける名前(必須)
- `vpc_cidr`: VPC の CIDR ブロック。`/16` を想定する(必須)
- `az_count`: サブネットを作る AZ の数(既定 `2`、2 以上)

## 出力

- `public_subnet_ids`: パブリックサブネットの ID のリスト
- `vpc_id`: VPC の ID
