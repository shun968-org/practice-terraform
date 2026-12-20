# 16_rds_multi_az: RDS PostgreSQL をマルチ AZ で構成する

## 何の練習か

RDS のマルチ AZ 配置を作り、フェイルオーバーで何が起きるかを自分の手で確かめる。

- DB サブネットグループで、DB を置いてよいサブネット(AZ)の集合を定義する。
- マスターパスワードを RDS に生成させ、Secrets Manager に保管させる。
  - コードにも variable にもパスワードを書かない。
- 手動フェイルオーバーを起こし、エンドポイントの指す先が別の AZ に変わるのを見る。
- マルチ AZ を variable で切り替え、シングル AZ との違いを比べる。
- 公開していない DB に、確認用の踏み台から接続する(任意)。
  - `count` による「作る / 作らない」の切り替えを学ぶ。
- 最初からマルチ AZ である Aurora DSQL との違いを整理する。

## 作るもの

デフォルト(`az_count = 2`、`multi_az = true`、`create_bastion = false`)では次を作る。

- VPC 1 つ(`10.16.0.0/16`)
- isolated サブネット 2 つ(2 AZ、インターネットへの経路なし)とルートテーブル
- DB サブネットグループ 1 つ
- セキュリティグループ 1 つ(DB 用)
- RDS PostgreSQL の DB インスタンス 1 つ
  - `db.t4g.micro`、ストレージ 20 GiB(gp3、暗号化あり)
  - マルチ AZ 配置(別の AZ にスタンバイが作られる)
  - パブリックアクセスなし
- Secrets Manager のシークレット 1 つ(RDS が自動で作成し、管理する)

`create_bastion = true` にすると、確認用の踏み台まわりを追加で作る。

- インターネットゲートウェイ、踏み台用の public サブネットとルートテーブル
- 踏み台の EC2 インスタンス(`t4g.micro`、`psql` を導入済み)
- 踏み台用のセキュリティグループと IAM ロール(Session Manager 用)
- DB のセキュリティグループへの、踏み台からの 5432 番の許可

演習用に、次の設定で `terraform destroy` だけで消せるようにしている。本番では逆にする。

- `skip_final_snapshot = true`: 削除時に最終スナップショットを取らない。
- `deletion_protection = false`: 削除保護を付けない。
- `backup_retention_period = 0`: 自動バックアップを取らない。

### マルチ AZ 配置の仕組み

- プライマリとは別の AZ にスタンバイが作られ、データが同期的に複製される。
- スタンバイは待機専用で、接続も読み取りもできない。
- アプリケーションは常に 1 つのエンドポイント(DNS 名)に接続する。
- フェイルオーバーではスタンバイがプライマリに昇格し、
  エンドポイントの DNS が新しいプライマリの IP アドレスを指すように切り替わる。
  - エンドポイントの名前は変わらない。
  - 切り替えの間は接続が切れる。アプリケーション側に再接続の仕組みが必要である。

### 公開していない DB への接続方法

DB は isolated サブネットにあり、パブリックアクセスも無効である。
開発 PC から直接は接続できない。この演習では次のように確認する。

- フェイルオーバーの確認だけなら、DB に接続する必要はない。
  - AWS CLI と `dig` で、開発 PC から確認できる。
- SQL を実行して確認したい場合は、`create_bastion = true` で踏み台を作る。
  - 踏み台には Session Manager で入り、踏み台の上で `psql` を実行する。
  - SSH の鍵も、インバウンドのポート開放も必要ない。

開発 PC の `psql` から接続する方法(ポートフォワーディング)は `19_rds_bastion` で扱う。

### Aurora DSQL との違い

`09_dsql` で使った Aurora DSQL は、最初から複数の AZ にまたがって動く。

- 構成
  - RDS: プライマリ 1 台とスタンバイ 1 台。マルチ AZ は自分で選ぶ設定である。
  - DSQL: 単一リージョンのクラスターでも 3 つの AZ にまたがる。設定項目がない。
- 障害時の動き
  - RDS: スタンバイへのフェイルオーバーが起き、その間は接続が切れる。
  - DSQL: 待機系という考え方がなく、フェイルオーバーの操作もない。
- ネットワーク
  - RDS: VPC、DB サブネットグループ、セキュリティグループを用意する。
  - DSQL: VPC を必要としない。
- 認証
  - RDS: ユーザー名とパスワード(この演習では Secrets Manager で管理)。
  - DSQL: IAM 認証のトークン。
- 料金
  - RDS: インスタンスの時間課金。マルチ AZ ではスタンバイの分も増える。
  - DSQL: 使った分だけの従量課金。
- 互換性
  - RDS: 通常の PostgreSQL であり、拡張機能なども広く使える。
  - DSQL: PostgreSQL 互換だが、使えない機能がある。

## 構成図

![RDS PostgreSQL のマルチ AZ 配置と任意の踏み台の構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
- `variables.tf`: AZ の数、マルチ AZ の有無、踏み台の有無、DB のバージョンと
  インスタンスクラス、VPC の CIDR を variable として定義する。
- `locals.tf`: AZ の map と、踏み台まわりのリソースを作る数(0 か 1)を計算する。
- `network.tf`: VPC、isolated サブネット、経路のないルートテーブルを定義する。
- `database.tf`: DB サブネットグループ、DB 用セキュリティグループ、
  DB インスタンスを定義する。
- `bastion.tf`: 確認用の踏み台と、それに必要なネットワーク、セキュリティグループ、
  IAM ロールを定義する。
  - すべてのリソースが `count` を持ち、`create_bastion = false` では作られない。
- `outputs.tf`: DB のエンドポイント、識別子、シークレットの ARN などを出力する。
- `diagrams/architecture.drawio`: 構成図のソース。
- `images/architecture.png`: draw.io CLI で出力した画像。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。

1. コンソールにサインインし、リージョンを「東京」にする。
2. 「VPC」で VPC(`10.16.0.0/16`)を作成する。
   - 2 つの AZ にサブネットを 1 つずつ作成する(`10.16.0.0/24`、`10.16.1.0/24`)。
   - 経路を追加しないルートテーブルを作成し、両方のサブネットに関連付ける。
3. 「EC2」でセキュリティグループを作成する。
   - 作成した VPC を選ぶ。インバウンドのルールは追加しない。
4. 「RDS」でサブネットグループを作成する。
   - 作成した VPC を選び、2 つの AZ と手順 2 のサブネットを選ぶ。
5. 「RDS」でデータベースを作成する。
   - エンジンに PostgreSQL を選ぶ。
   - 可用性の設定で、マルチ AZ の DB インスタンス(スタンバイ 1 つ)を選ぶ。
     - 無料利用枠向けのテンプレートではマルチ AZ を選べないことがある。
   - 認証情報の管理に AWS Secrets Manager を選ぶ。
   - インスタンスクラスに `db.t4g.micro`、ストレージに gp3 の 20 GiB を選ぶ。
   - 接続の設定で、作成した VPC、手順 4 のサブネットグループ、
     手順 3 のセキュリティグループを選ぶ。パブリックアクセスは「なし」にする。
   - 追加設定で、最初のデータベース名に `practice` を入力する。
   - 追加設定で、自動バックアップと削除保護を無効にする。
6. ステータスが「利用可能」になるまで待つ。
7. DB インスタンスの詳細画面で、エンドポイント、AZ、セカンダリ AZ を確認する。

フェイルオーバーは、DB インスタンスを選んで再起動を選び、
フェイルオーバーを伴う再起動のチェックを入れて実行する。

片付けるときは、DB インスタンスを削除する。
最終スナップショットを作成しない設定を選ぶ。
そのあとサブネットグループ、セキュリティグループ、VPC を削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `plan` で `9 to add` になることを確認する。
- マルチ AZ の DB インスタンスの作成には十数分以上かかる。

SQL でも確認したい場合は、踏み台を追加する。あとから追加しても DB は作り直されない。

```bash
terraform apply -var create_bastion=true
```

- 踏み台まわりの 12 個のリソースが追加される。
- 以降の `apply` や `destroy` でも同じ `-var` を付ける。
  付けずに `apply` すると踏み台が削除される。

## 確認

### 配置の確認

```bash
ID=$(terraform output -raw db_identifier)

aws rds describe-db-instances --db-instance-identifier "$ID" \
  --query 'DBInstances[0].[
    MultiAZ, AvailabilityZone, SecondaryAvailabilityZone
  ]' --output text
```

- `True`、プライマリの AZ、スタンバイの AZ の順に表示される。

エンドポイントが指す IP アドレスを確認する。

```bash
dig +short "$(terraform output -raw db_address)"
terraform output isolated_subnet_cidrs
```

- `dig` はプライベート IP アドレスを 1 つ返す。
  - 名前は VPC の外からも引けるが、返るのは VPC 内のアドレスであり、接続はできない。
- その IP アドレスが含まれる CIDR の AZ が、プライマリの AZ と一致することを確認する。

パスワードがコードにも state にもなく、Secrets Manager にあることを確認する。

```bash
aws secretsmanager get-secret-value \
  --secret-id "$(terraform output -raw master_user_secret_arn)" \
  --query SecretString --output text
```

- `username` と `password` を含む JSON が表示される。
- `terraform.tfstate` では、DB インスタンスの `password` が `null` になっている。

### 手動フェイルオーバー

```bash
aws rds reboot-db-instance --db-instance-identifier "$ID" --force-failover
aws rds wait db-instance-available --db-instance-identifier "$ID"
```

完了したら「配置の確認」のコマンドをもう一度実行する。

- プライマリの AZ とスタンバイの AZ が入れ替わっている。
- `dig` が返す IP アドレスが、もう一方の AZ の CIDR のものに変わっている。
- エンドポイントの名前(`db_address`)は変わっていない。

切り替え中に `dig` を数秒おきに繰り返すと、IP アドレスが変わる瞬間を観察できる。

RDS が記録したイベントを確認する。

```bash
aws rds describe-events --source-type db-instance \
  --source-identifier "$ID" --duration 30 \
  --query 'Events[].[Date, Message]' --output text
```

- フェイルオーバーの開始と完了が記録されている。

### シングル AZ との比較

```bash
terraform apply -var multi_az=false
```

- `plan` では DB インスタンスが `update in-place` になる。作り直しにはならない。
- 反映後、「配置の確認」でスタンバイの AZ が表示されなくなる。
- この状態で手動フェイルオーバーのコマンドを実行するとエラーになる。
  - 切り替える先のスタンバイがないためである。
- シングル AZ では、AZ 障害のときに DB が復旧するまで待つしかない。

確認が終わったら `-var` を外して `apply` し、マルチ AZ に戻す。

### SQL での確認(踏み台を作った場合)

Session Manager で踏み台に入る。次のどちらかで行う。

- コンソールの EC2 で踏み台を選び、接続の画面から Session Manager を選ぶ。
- 開発 PC に Session Manager プラグインを入れ、次を実行する。

```bash
aws ssm start-session --target "$(terraform output -raw bastion_instance_id)"
```

踏み台の上で `psql` を実行する。
ホスト名には `terraform output -raw db_address` の値を使う。
パスワードには、上で Secrets Manager から取得した値を入力する。

```bash
psql -h <db_address の値> -U postgres -d practice
```

```sql
SELECT inet_server_addr(), now();
```

- 接続先のサーバーの IP アドレスが表示される。`dig` の結果と同じである。
- 接続したままフェイルオーバーを起こすと、接続が切れる。
- 再接続して同じ SQL を実行すると、IP アドレスが変わっている。

## 片付け

```bash
terraform destroy
```

- 踏み台を作った場合は `-var create_bastion=true` を付けなくても、すべて削除される。
- 最終スナップショットは作られない。DB のデータは残らない。
- RDS が作成した Secrets Manager のシークレットは、DB の削除とともに削除される。

## コスト

時間課金のリソースを含む。作業が終わったらその日のうちに `destroy` する。

- RDS の DB インスタンス: 起動している時間に対して課金される。
  - マルチ AZ ではスタンバイの分も課金され、シングル AZ より高くなる。
- RDS のストレージ: 確保した容量に対して課金される。
  - マルチ AZ ではスタンバイの分もかかる。
- Secrets Manager のシークレット: 保持している期間に対して課金される。
- 踏み台を作った場合は、次も課金される。
  - EC2 インスタンス: 起動している時間に対して課金される。
  - パブリック IPv4 アドレス: 保有している時間に対して課金される。
- VPC、サブネット、ルートテーブル、セキュリティグループ、
  DB サブネットグループに料金はかからない。
