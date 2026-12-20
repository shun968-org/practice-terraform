# 14_multi_az_network: 2 AZ × 3 層のネットワークを作る

## 何の練習か

複数の AZ にまたがる 3 層(public / private / isolated)の VPC を作り、
AZ 障害を前提にしたネットワーク設計を学ぶ。

- AZ の map に対する `for_each` で、同じ形のリソースを AZ ごとに作る。
- NAT Gateway の「1 台共有」と「AZ ごと」を variable 1 つで切り替える。
  - 切り替えの判断を `locals.tf` の 1 か所に集め、リソース側に条件分岐を書かない。
- variable の `validation` で、想定外の値を `plan` の時点で弾く。
- S3 のゲートウェイ型 VPC エンドポイントをルートテーブルに関連付ける。

## 作るもの

デフォルト(`az_count = 2`、`nat_gateway_mode = "single"`)では次を作る。

- VPC 1 つ(`10.14.0.0/16`)
- インターネットゲートウェイ 1 つ
- サブネット 6 つ(2 AZ × 3 層、それぞれ `/20`)
  - public: インターネットゲートウェイへの経路を持つ。ALB や NAT Gateway を置く。
  - private: NAT Gateway 経由で外に出られる。アプリを置く。
  - isolated: インターネットへの経路を持たない。データベースを置く。
- NAT Gateway と Elastic IP
  - `single`: 先頭の AZ に 1 組だけ作り、全 AZ の private サブネットで共有する。
  - `per_az`: AZ ごとに 1 組ずつ作る。
- ルートテーブル
  - public 用 1 つ(全 AZ で共有)
  - private 用を AZ ごとに 1 つ
  - isolated 用 1 つ(全 AZ で共有、デフォルトルートなし)
- S3 のゲートウェイ型 VPC エンドポイント 1 つ
  - private 用と isolated 用のルートテーブルに関連付ける。

EC2 などのサーバーは作らない。ネットワークの形だけを作って確認する。

### NAT Gateway の置き方と AZ 障害

NAT Gateway は 1 つの AZ に属する。その AZ が落ちると NAT Gateway も使えなくなる。

- `single`(1 台共有)
  - NAT Gateway のある AZ が落ちると、ほかの AZ の private サブネットも
    インターネットへ出られなくなる。
    - 外部 API の呼び出し、パッケージの取得、VPC エンドポイントのない
      AWS サービスへのアクセスが全 AZ で止まる。
    - サーバー自体は動いているため、障害に気づきにくい。
  - NAT Gateway のない AZ が落ちた場合、影響はその AZ の中だけで済む。
  - ほかの AZ から NAT Gateway へ向かう通信は AZ をまたぐため、
    AZ 間のデータ転送料金がかかる。
- `per_az`(AZ ごと)
  - どの AZ が落ちても、影響はその AZ の中だけで済む。
  - NAT Gateway の時間課金が AZ の数だけかかる。

どちらの場合も、次の通信は NAT Gateway を通らないため影響を受けない。

- ALB など public サブネットから入ってくる通信
- S3 への通信(ゲートウェイ型 VPC エンドポイントを通る)
- VPC 内の通信

演習や開発環境では `single`、止められない本番環境では `per_az` を選ぶのが目安である。

### AZ を 2 つにするか 3 つにするか

デフォルトは 2 AZ である。`az_count = 3` で 3 AZ にできる。

- 1 AZ を失ったときに残る処理能力が違う。
  - 2 AZ では 50% が残る。平常時に各 AZ で 2 倍の余力を持つ必要がある。
  - 3 AZ では約 67% が残る。余力は 1.5 倍で済む。
- 過半数(クォーラム)で合意を取る仕組みは 3 AZ を必要とする。
  - 2 AZ では、片方を失うと過半数を作れない。
  - 自前で運用する分散データベースやクラスター管理ソフトウェアなどが該当する。
- AZ を増やすと、`per_az` の NAT Gateway など AZ ごとに置くリソースの料金も増える。

ALB と数台のサーバー、マルチ AZ の RDS という構成なら 2 AZ で足りる。
3 AZ は、上のどちらかの理由があるときに選ぶ。

### `07_vpc` との違い

`07_vpc` は「2 AZ、public サブネットだけ」の最小構成である。この演習との差は次のとおり。

- 層の数: `07_vpc` は public だけである。
  この演習は private と isolated を加え、置くものによって外との距離を変える。
- 外向きの経路: `07_vpc` はインターネットゲートウェイだけである。
  この演習は NAT Gateway と VPC エンドポイントを加える。
- ルートテーブル: `07_vpc` は 1 つで足りる。
  この演習は層ごと(private は AZ ごと)に分ける。
- 料金: `07_vpc` は無料のリソースだけである。
  この演習は NAT Gateway に時間課金がかかる。

## 構成図

![2 AZ × 3 層のサブネットと IGW、NAT Gateway、S3 エンドポイントの構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
- `variables.tf`: AZ の数、NAT Gateway の置き方、VPC の CIDR を variable として定義する。
- `locals.tf`: AZ の map、層ごとの CIDR の割り当て、NAT Gateway を置く AZ を計算する。
  - NAT Gateway の切り替えの判断はこのファイルだけにある。
- `main.tf`: VPC、インターネットゲートウェイ、3 層のサブネットを定義する。
- `nat.tf`: NAT Gateway とその Elastic IP を定義する。
- `routes.tf`: 層ごとのルートテーブル、経路、サブネットへの関連付けを定義する。
- `endpoints.tf`: S3 のゲートウェイ型 VPC エンドポイントを定義する。
- `outputs.tf`: VPC、サブネット、NAT Gateway などの ID を出力する。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。

VPC の作成画面には、VPC とサブネットなどをまとめて作る選択肢がある。
ここでは仕組みを追えるよう、1 つずつ作る手順を書く。

1. コンソールにサインインし、リージョンを「東京」にして「VPC」を開く。
2. VPC を作成する。
   - 作成対象は VPC のみを選び、IPv4 CIDR に `10.14.0.0/16` を指定する。
   - 作成後、VPC の設定を編集して DNS ホスト名を有効にする。
3. インターネットゲートウェイを作成し、作成した VPC にアタッチする。
4. サブネットを 6 つ作成する。AZ を 2 つ選び、それぞれに 3 つずつ作る。
   - public: `10.14.0.0/20`、`10.14.16.0/20`
   - private: `10.14.64.0/20`、`10.14.80.0/20`
   - isolated: `10.14.128.0/20`、`10.14.144.0/20`
5. Elastic IP を 1 つ割り当てる。
6. NAT Gateway を作成する。
   - サブネットに 1 つ目の AZ の public サブネットを選ぶ。
   - 接続タイプはパブリックとし、手順 5 の Elastic IP を割り当てる。
   - AZ ごとに置く場合は、手順 5 と 6 を AZ の数だけ繰り返す。
7. public 用のルートテーブルを 1 つ作成する。
   - 送信先 `0.0.0.0/0`、ターゲットをインターネットゲートウェイとする経路を追加する。
   - public サブネット 2 つを関連付ける。
8. private 用のルートテーブルを AZ ごとに 1 つずつ作成する。
   - 送信先 `0.0.0.0/0`、ターゲットを NAT Gateway とする経路を追加する。
   - 1 台共有の場合は、どちらのルートテーブルも同じ NAT Gateway を指す。
   - それぞれ同じ AZ の private サブネットを関連付ける。
9. isolated 用のルートテーブルを 1 つ作成する。
   - 経路は追加しない。isolated サブネット 2 つを関連付ける。
10. エンドポイントを作成する。
    - AWS のサービスから S3 を選び、タイプが Gateway のものを選ぶ。
    - VPC を選び、private 用と isolated 用のルートテーブルを関連付ける。

片付けるときは、NAT Gateway を削除してから Elastic IP を解放する。
そのあと VPC エンドポイント、サブネット、ルートテーブル、
インターネットゲートウェイ、VPC を削除する。

手作業では 20 個以上のリソースを順番に作ることになる。
Terraform では AZ を 3 つに増やす場合も variable を 1 つ変えるだけで済む。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `plan` で `24 to add` になることを確認する。
- NAT Gateway の作成に数分かかる。

NAT Gateway を AZ ごとの構成に切り替える。

```bash
terraform plan -var nat_gateway_mode=per_az
terraform apply -var nat_gateway_mode=per_az
```

- `plan` で `2 to add, 1 to change` になることを確認する。
  - 追加されるのは、2 つ目の AZ の Elastic IP と NAT Gateway である。
  - 変更されるのは、2 つ目の AZ の private 用ルートテーブルの経路である。
  - サブネットやルートテーブル自体は作り直されない。
- 確認が終わったら `-var` を外して `apply` し、`single` に戻す。

AZ を 3 つにする場合は `-var az_count=3` を付ける。
`-var nat_gateway_mode=other` のように想定外の値を渡すと、
`validation` によって `plan` がエラーになることも確認する。

## 確認

```bash
terraform output
terraform state list
```

- `nat_gateway_for_private_subnet` で、各 AZ が使う NAT Gateway を確認する。
  - `single` ではすべての AZ が同じ ID になる。
  - `per_az` では AZ ごとに違う ID になる。
- `state list` で、リソースのアドレスが AZ 名で区別されていることを確認する。
  - 例: `aws_subnet.private["ap-northeast-1a"]`

層ごとの経路の違いを AWS CLI で確認する。

```bash
VPC_ID=$(terraform output -raw vpc_id)

aws ec2 describe-route-tables \
  --filters "Name=vpc-id,Values=${VPC_ID}" \
  --query 'RouteTables[].{
    Name: Tags[?Key==`Name`]|[0].Value,
    Routes: Routes[].[
      DestinationCidrBlock || DestinationPrefixListId,
      GatewayId || NatGatewayId
    ]
  }'
```

- public: `0.0.0.0/0` の行き先がインターネットゲートウェイ(`igw-`)である。
- private: `0.0.0.0/0` の行き先が NAT Gateway(`nat-`)である。
  - S3 のプレフィックスリスト(`pl-`)の行き先が VPC エンドポイント(`vpce-`)である。
- isolated: `0.0.0.0/0` がなく、VPC 内(`local`)と S3 への経路だけがある。
- 名前のないルートテーブルは VPC のメインルートテーブルで、どのサブネットも使っていない。

コンソールでは、VPC の画面でリソースマップを開くと、
サブネット、ルートテーブル、ゲートウェイのつながりを図で確認できる。

## 片付け

```bash
terraform destroy
```

`per_az` で `apply` したままの場合も、そのまま `destroy` すればすべて削除される。

## コスト

時間課金のリソースを含む。作業が終わったらその日のうちに `destroy` する。

- NAT Gateway: 存在する時間に対する課金と、通したデータ量に対する課金がある。
  - `per_az` では AZ の数だけ時間課金がかかる。
- Elastic IP(パブリック IPv4 アドレス): 保有している時間に対して課金される。
  - NAT Gateway 1 台につき 1 つ使う。
- VPC、サブネット、ルートテーブル、インターネットゲートウェイ、
  S3 のゲートウェイ型 VPC エンドポイントに料金はかからない。
