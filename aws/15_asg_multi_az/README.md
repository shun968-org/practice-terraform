# 15_asg_multi_az: 複数 AZ の Auto Scaling Group を ALB の背後に置く

## 何の練習か

EC2 インスタンスを複数の AZ に分散させ、AZ 単位の障害に耐える構成を学ぶ。

- 起動テンプレートと Auto Scaling Group の役割の違いを知る。
  - 起動テンプレート: どんなインスタンスを起動するか。
  - Auto Scaling Group: 何台を、どの AZ に置き、何をもって健全とみなすか。
- ALB のヘルスチェックと Auto Scaling Group のヘルスチェックの関係を知る。
- インスタンスの停止と ALB のゾーンシフトで AZ 障害を再現する。
- Terraform では次を学ぶ。
  - SSM の公開パラメータから AMI ID を引く data source
  - `filebase64` による user data の読み込み
  - `dynamic` ブロックによる繰り返しブロックの生成

## 作るもの

デフォルト(`az_count = 2`、`instance_count = 2`)では次を作る。

- VPC 1 つ(`10.15.0.0/16`)、インターネットゲートウェイ、public サブネット 2 つ
- ALB(インターネット向け、HTTP 80 番)、ターゲットグループ、リスナー
  - ゾーンシフトを有効にする。
- 起動テンプレート
  - Amazon Linux 2023(arm64)の最新 AMI、`t4g.micro`
  - IMDSv2 必須
  - user data で Web サーバーを入れ、自分の AZ とインスタンス ID を返す。
- Auto Scaling Group(2 台固定、AZ ごとに 1 台ずつ配置される)
- セキュリティグループ 2 つ(ALB 用、インスタンス用)
- IAM ロールとインスタンスプロファイル(Session Manager 用)

### インスタンスを public サブネットに置く理由

インスタンスには外向きの経路が必要である。

- user data が `dnf` でパッケージを取得する。
- SSM Agent が Systems Manager に接続する(Session Manager の前提)。

private サブネットに置く場合、この経路のために NAT Gateway か
複数のインターフェイス型 VPC エンドポイントが必要になり、どちらも時間課金がかかる。
この演習の主題は AZ 分散であり、ネットワークの層分けは `14_multi_az_network` で扱った。
そのため、インスタンスを public サブネットに置いてパブリック IP を付け、
NAT Gateway を作らない。

代わりに、セキュリティグループで入口を絞る。

- インスタンスが受け付けるのは、ALB のセキュリティグループからの 80 番だけである。
- SSH(22 番)は開けず、キーペアも作らない。ログインは Session Manager で行う。

本番では、インスタンスを private サブネットに置き、
`14_multi_az_network` のように NAT Gateway を通して外に出す構成が基本である。

## 構成図

![ALB と 2 つの AZ にまたがる Auto Scaling Group の構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
- `variables.tf`: AZ の数、インスタンスの台数とタイプ、許可する送信元 CIDR、
  VPC の CIDR を variable として定義する。
- `locals.tf`: AZ の map、AZ 名と AZ ID の対応、インスタンスに付けるタグを計算する。
- `network.tf`: VPC、サブネット、ルートテーブル、セキュリティグループを定義する。
- `alb.tf`: ALB、ターゲットグループ(ヘルスチェック)、リスナーを定義する。
- `compute.tf`: AMI の参照、IAM ロール、起動テンプレート、
  Auto Scaling Group を定義する。
- `user_data.sh`: インスタンスの初回起動時に実行されるシェルスクリプトである。
  - Web サーバーを入れ、AZ とインスタンス ID を返すページを作る。
- `outputs.tf`: ALB の URL と ARN、Auto Scaling Group の名前などを出力する。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。

1. コンソールにサインインし、リージョンを「東京」にする。
2. 「VPC」で VPC(`10.15.0.0/16`)とインターネットゲートウェイを作成する。
   - 2 つの AZ に public サブネットを 1 つずつ作成する。
   - パブリック IPv4 アドレスの自動割り当てを、両方のサブネットで有効にする。
   - `0.0.0.0/0` をインターネットゲートウェイへ向けるルートテーブルを作成し、
     両方のサブネットに関連付ける。
3. 「EC2」でセキュリティグループを 2 つ作成する。
   - ALB 用: インバウンドに HTTP(80)を許可する。
   - インスタンス用: インバウンドに HTTP(80)を許可し、
     送信元に ALB 用のセキュリティグループを指定する。
4. 「IAM」で EC2 用のロールを作成する。
   - 信頼するエンティティに EC2 を選ぶ。
   - 許可ポリシーに `AmazonSSMManagedInstanceCore` を付ける。
5. 「EC2」で起動テンプレートを作成する。
   - AMI に Amazon Linux 2023(Arm)、インスタンスタイプに `t4g.micro` を選ぶ。
   - キーペアは指定しない。
   - セキュリティグループにインスタンス用のものを選ぶ。
   - 高度な詳細で、IAM インスタンスプロファイルに手順 4 のロールを選ぶ。
   - 高度な詳細で、メタデータのバージョンを V2 のみ(トークン必須)にする。
   - 高度な詳細のユーザーデータに `user_data.sh` の内容を貼り付ける。
6. ターゲットグループを作成する。
   - ターゲットタイプはインスタンス、プロトコルは HTTP、ポートは 80 とする。
   - ヘルスチェックのパスは `/` とする。ターゲットはここでは登録しない。
7. ロードバランサーを作成する。
   - 種類は Application Load Balancer、スキームはインターネット向けとする。
   - 2 つの AZ の public サブネットと、ALB 用のセキュリティグループを選ぶ。
   - リスナー HTTP:80 の転送先に手順 6 のターゲットグループを選ぶ。
8. 作成した ALB の属性を編集し、ARC ゾーンシフトの統合を有効にする。
9. Auto Scaling グループを作成する。
   - 手順 5 の起動テンプレートを選ぶ。
   - VPC と 2 つの public サブネットを選ぶ。
   - 既存のロードバランサーにアタッチし、手順 6 のターゲットグループを選ぶ。
   - Elastic Load Balancing のヘルスチェックを有効にする。
   - 希望する容量、最小、最大をすべて 2 にする。

片付けるときは、Auto Scaling グループ、ALB、ターゲットグループ、
起動テンプレート、VPC、IAM ロールの順に削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `plan` で `22 to add` になることを確認する。
- ALB の作成とインスタンスの起動に数分かかる。

ALB へのアクセスを自分の IP アドレスだけに絞る場合は、variable で指定する。

```bash
terraform apply -var allowed_cidr=203.0.113.10/32
```

## 確認

### AZ 間の分散

`apply` の直後はインスタンスが user data を実行中のため、1〜2 分待ってから確認する。

```bash
URL=$(terraform output -raw url)

while true; do
  curl -s --max-time 2 "$URL" || echo "(no response)"
  sleep 1
done
```

- `az=... az_id=... instance_id=...` の行が繰り返し表示される。
- 2 つの AZ のインスタンスが交互に応答することを確認する。
- このループは次の 2 つの実験でも使う。別のターミナルで動かしたままにする。

ターゲットのヘルスチェック結果を確認する。

```bash
TG_ARN=$(terraform output -raw target_group_arn)

aws elbv2 describe-target-health \
  --target-group-arn "$TG_ARN" --include All \
  --query 'TargetHealthDescriptions[].[
    Target.Id, TargetHealth.State, AdministrativeOverride.State
  ]' --output text
```

- すべてのインスタンスが `healthy` であることを確認する。

Session Manager でインスタンスに入れることも確認する。
コンソールの EC2 でインスタンスを選び、接続の画面から Session Manager を選ぶ。

### 実験 1: インスタンスを停止する

片方の AZ のインスタンスを終了させ、Auto Scaling Group が補充する様子を見る。

```bash
aws ec2 describe-instances \
  --filters "Name=tag:Exercise,Values=15_asg_multi_az" \
    "Name=instance-state-name,Values=running" \
  --query 'Reservations[].Instances[].[
    InstanceId, Placement.AvailabilityZone
  ]' --output text

aws ec2 terminate-instances --instance-ids <片方の AZ のインスタンス ID>
```

- `curl` のループの応答が、残った AZ のインスタンスだけになる。
- 数分後、新しいインスタンス ID の応答が同じ AZ から返るようになる。

Auto Scaling Group の動きを履歴で確認する。

```bash
aws autoscaling describe-scaling-activities \
  --auto-scaling-group-name "$(terraform output -raw asg_name)" \
  --query 'Activities[].[StartTime, Description, Cause]' --output text
```

- インスタンスが異常と判定され、代わりのインスタンスが起動された記録が残る。

この実験で落ちたのはインスタンスだけで、AZ 自体は正常である。
そのため Auto Scaling Group は、AZ 間の均等を保つよう同じ AZ に補充する。

### 実験 2: ALB のゾーンシフト

ゾーンシフトは、指定した AZ へのトラフィックを一時的に止める機能である。
AZ の調子が悪いときに、原因を調べる前にまずその AZ を切り離すために使う。

前提として、ロードバランサーごとにゾーンシフトの統合を有効にしておく必要がある。
デフォルトでは無効である。この演習では `alb.tf` の `enable_zonal_shift = true` で
有効にしている。無効のままではゾーンシフトを開始できない。

切り離す AZ は、AZ 名ではなく AZ ID(`apne1-az4` など)で指定する。

```bash
terraform output availability_zone_ids

aws arc-zonal-shift start-zonal-shift \
  --resource-identifier "$(terraform output -raw alb_arn)" \
  --away-from <切り離す AZ の AZ ID> \
  --expires-in 10m \
  --comment "practice-terraform 15"
```

- 出力の `zonalShiftId` を控える。
- `curl` のループの応答が、残った AZ のインスタンスだけになる。
- 上の `describe-target-health` をもう一度実行する。
  - 切り離した AZ のインスタンスは `healthy` のまま、
    3 列目が `zonal_shift_active` になる。
- インスタンスは終了も補充もされない。
  - ゾーンシフトはヘルスチェックの結果を変えないため、
    Auto Scaling Group から見るとインスタンスは健全なままである。
- `dig +short "$(terraform output -raw alb_dns_name)"` を実行する。
  - 切り離した AZ の分の IP アドレスが DNS から外れ、返る数が減る。

実験 1 との違いは、サーバーに手を付けずに入口だけを切り替えている点である。
残った AZ だけで全リクエストを処理することになるため、
実際の運用では、残りの AZ に十分な台数があることを確かめてから開始する。

確認が終わったらゾーンシフトを取り消す。取り消さなくても 10 分で期限切れになる。

```bash
aws arc-zonal-shift cancel-zonal-shift --zonal-shift-id <zonalShiftId>
```

- `curl` のループの応答が、2 つの AZ に戻ることを確認する。

ゾーンシフトは、コンソールのロードバランサーの画面と
Amazon Application Recovery Controller(ARC)の画面からも開始できる。

## 片付け

ゾーンシフトが有効なままの場合は、先に取り消す。

```bash
terraform destroy
```

## コスト

時間課金のリソースを含む。作業が終わったらその日のうちに `destroy` する。

- ALB: 存在する時間に対する課金と、処理量に対する課金がある。
- EC2 インスタンス: 起動している時間に対して、台数分が課金される。
  - ルートボリューム(EBS)の料金もかかる。
- パブリック IPv4 アドレス: 保有している時間に対して課金される。
  - インスタンスと ALB がそれぞれ AZ の数だけ使う。
- NAT Gateway は作らないため、その料金はかからない。
- VPC、サブネット、セキュリティグループ、IAM ロール、起動テンプレート、
  Auto Scaling Group 自体に料金はかからない。
- ゾーンシフトの利用に追加料金がかかるかどうかは、
  実行前に ARC の料金ページで確認する。
