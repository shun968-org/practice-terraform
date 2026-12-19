# practice-terraform

Terraform で AWS 上に環境を構築する演習用リポジトリである。

## ディレクトリ構成

演習ごとに `aws/<練習内容>/` を作り、その直下に `*.tf` を置く。各ディレクトリは独立したルートモジュールとして扱う。

```text
aws/
└── <練習内容>/
    ├── terraform.tf
    ├── backend.tf
    ├── providers.tf
    ├── main.tf
    ├── variables.tf
    ├── outputs.tf
    └── locals.tf
```

## コーディング規約

Terraform 公式の標準構成に従う。

- [Style Guide](https://developer.hashicorp.com/terraform/language/style)
- [Standard Module Structure](https://developer.hashicorp.com/terraform/language/modules/develop/structure)

ファイルは次のように分割する。不要なファイルは作らない。

| ファイル | 内容 |
| --- | --- |
| `terraform.tf` | `terraform` ブロック(`required_version`、`required_providers`) |
| `backend.tf` | backend 設定 |
| `providers.tf` | `provider` ブロック |
| `main.tf` | resource と data source |
| `variables.tf` | variable(アルファベット順) |
| `outputs.tf` | output(アルファベット順) |
| `locals.tf` | local 値 |

`main.tf` が大きくなったら `network.tf`、`storage.tf`、`compute.tf` のように用途別に分割する。

コミット前に `terraform fmt` と `terraform validate` を実行する。
