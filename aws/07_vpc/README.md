# 07_vpc: 2 AZ のパブリックサブネットだけの最小 VPC を作る

## 何の練習か

インターネットに出られる最小の VPC を作り、ネットワークの部品のつながりを理解する。

- VPC、サブネット、インターネットゲートウェイ、ルートテーブルの関係を知る。
- `count` で同じ形のリソースを複数作る。
- `for_each` で map の要素ごとにリソースを作る。
- `cidrsubnet` でサブネットの CIDR を計算する。
- data source `aws_availability_zones` で AZ の一覧を取得する。
- セキュリティグループのルールを専用のリソースで定義する。

## 作るもの

- VPC 1 つ(`10.0.0.0/16`)
- パブリックサブネット 2 つ(2 つの AZ に 1 つずつ、`/24`)
- インターネットゲートウェイ 1 つ
- ルートテーブル 1 つ(IGW 向けのデフォルトルート)と、サブネットへの関連付け 2 つ
- セキュリティグループ 1 つ
  - インバウンド: HTTP(80)と HTTPS(443)を許可する。
  - アウトバウンド: すべて許可する。

プライベートサブネットと NAT Gateway は作らない。`14_multi_az_network` で扱う。
セキュリティグループはどのリソースにも付けないため、何も公開されない。

## 構成図

![VPC、2 つの AZ のパブリックサブネット、ルートテーブル、IGW の構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider のリージョンと `default_tags` を定義する。
- `locals.tf`: 名前の prefix と、セキュリティグループで開けるポートの map を定義する。
- `main.tf`: AZ の data source、VPC、サブネット、IGW、ルートテーブルを定義する。
- `security.tf`: セキュリティグループと、インバウンド・アウトバウンドのルールを定義する。
- `variables.tf`: VPC の CIDR と、使う AZ の数を変数として定義する。
- `outputs.tf`: VPC、サブネット、セキュリティグループの ID などを出力する。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。
部品のつながりを理解するため、まとめて作る機能は使わず 1 つずつ作る。

1. AWS マネジメントコンソールにサインインし、リージョンを「東京」にする。
2. サービス検索で「VPC」を開く。
3. VPC を作成する。「VPC のみ」を選び、IPv4 CIDR に `10.0.0.0/16` を入力する。
4. サブネットを 2 つ作成する。どちらも手順 3 の VPC を選ぶ。
   - 1 つ目: AZ を 1 つ選び、CIDR を `10.0.0.0/24` にする。
   - 2 つ目: 別の AZ を選び、CIDR を `10.0.1.0/24` にする。
5. 各サブネットの設定で、パブリック IPv4 アドレスの自動割り当てを有効にする。
6. インターネットゲートウェイを作成し、手順 3 の VPC にアタッチする。
7. ルートテーブルを作成する。手順 3 の VPC を選ぶ。
8. ルートテーブルにルートを追加する。
   - 送信先を `0.0.0.0/0`、ターゲットを手順 6 の IGW にする。
9. ルートテーブルのサブネットの関連付けで、手順 4 の 2 つのサブネットを選ぶ。
10. セキュリティグループを作成する。手順 3 の VPC を選ぶ。
    - インバウンドルールに HTTP と HTTPS を追加し、送信元を `0.0.0.0/0` にする。
    - アウトバウンドルールは、初めから入っている「すべて許可」のままにする。

片付けるときは、VPC を選んで削除する。
サブネット、IGW、ルートテーブル、セキュリティグループも一緒に削除される。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `plan`: `11 to add` になることを確認する。
  - `aws_subnet.public[0]` や `...ingress_rule.web["http"]` のように、
    `count` は番号、`for_each` はキーでリソースが区別されることを見る。
- `apply`: 確認に `yes` と答えると作成する。

## 確認

```bash
terraform output
terraform state list
```

- `public_subnet_cidrs` が `10.0.0.0/24` と `10.0.1.0/24` であることを確認する。
- `availability_zones` に異なる AZ が 2 つ並ぶことを確認する。
- コンソールの VPC の画面でリソースマップを開き、
  サブネット → ルートテーブル → IGW とつながっていることを確認する。

`cidrsubnet` の計算は `terraform console` で試せる。

```bash
terraform console
> cidrsubnet("10.0.0.0/16", 8, 0)
> cidrsubnet("10.0.0.0/16", 8, 1)
> cidrsubnet("10.0.0.0/16", 4, 1)
```

`count` と `for_each` の違いは、値を変えて `plan` の差分を見るとわかる。

```bash
terraform plan -var="az_count=3"
```

- サブネットと関連付けが 1 つずつ増える(`2 to add`)ことを確認する。
- `locals.tf` の `ingress_ports` から `http` の行を消して `plan` を実行する。
  - `["http"]` のルールだけが削除対象になり、`["https"]` は変わらないことを見る。
  - 確認したら行を元に戻す。

## 片付け

```bash
terraform destroy
```

## コスト

VPC、サブネット、インターネットゲートウェイ、ルートテーブル、
セキュリティグループそのものに料金はかからない。

料金がかかるのは、この中に置くリソース(EC2、NAT Gateway、ALB など)と、
パブリック IPv4 アドレスである。この演習ではどちらも作らない。
