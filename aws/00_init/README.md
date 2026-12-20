# 00_init: S3 バケットを 1 つ作る

## 何の練習か

Terraform の最小構成で AWS リソースを 1 つ作り、基本の操作の流れを体験する。

- `terraform.tf`、`providers.tf`、`main.tf`、`outputs.tf` の役割を知る。
- `init` → `plan` → `apply` → `destroy` の流れを知る。
- state ファイル(`terraform.tfstate`)に何が記録されるかを見る。

## 作るもの

- S3 バケット 1 つ(東京リージョン、設定はすべてデフォルト)

バケット名は全世界で一意である必要がある。
`bucket_prefix` に `practice-terraform-00-` を指定し、残りは自動生成に任せる。

## 構成図

![東京リージョンに S3 バケットを 1 つ作る構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン)を定義する。
- `main.tf`: S3 バケットのリソースを定義する。
- `outputs.tf`: 作成したバケットの名前を出力する。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `diagrams/architecture.drawio`: 構成図のソース。
- `images/architecture.png`: draw.io CLI で出力した画像。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。

1. AWS マネジメントコンソールにサインインし、リージョンを「東京」にする。
2. サービス検索で「S3」を開く。
3. 「バケットを作成」を選ぶ。
4. 「バケット名」に一意な名前を入力する(例: `practice-terraform-00-<任意の文字列>`)。
5. ほかの項目はデフォルトのまま、ページ下部の「バケットを作成」を選ぶ。
6. バケット一覧に作成したバケットが表示されることを確認する。

片付けるときは、一覧でバケットを選び「削除」を選ぶ。
確認欄にバケット名を入力して削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `init`: provider をダウンロードし、`.terraform/` と `.terraform.lock.hcl` を作る。
- `plan`: 作成されるリソースを表示する。`1 to add` になることを確認する。
- `apply`: 確認に `yes` と答えるとバケットを作る。

## 確認

```bash
terraform output bucket_name
terraform state list
terraform show
```

- `output` で実際に付いたバケット名を確認する。
- コンソールの S3 バケット一覧に同じ名前のバケットがあることを確認する。
- `terraform.tfstate` を開き、バケットの属性が記録されていることを確認する。

## 片付け

```bash
terraform destroy
```

## コスト

空のバケットに料金はかからない。
