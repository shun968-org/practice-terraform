# 19_rds_bastion: 踏み台経由で開発 PC から非公開の RDS に接続する

## 何の練習か

インターネットに公開していない RDS に、開発 PC から安全に接続する。
踏み台サーバは接続するときだけ立ち上げ、使い終わったら消す。

- `count` に 0 か 1 を渡し、variable でリソースの有無を切り替える。
- IAM ロールをインスタンスプロファイルで EC2 に渡す。
- セキュリティグループ同士を参照し、「踏み台からだけ」DB に入れるようにする。
- SSM Session Manager のポートフォワードで、SSH 鍵もインバウンドの開放も使わない。
- DB のパスワードを RDS と Secrets Manager に管理させ、コードに書かない。

## 作るもの

常に存在するもの(`bastion_enabled` に関係しない)は次のとおりである。

- VPC 1 つ
  - パブリックサブネット 1 つ(踏み台用)とインターネットゲートウェイ
  - 隔離サブネット 2 つ(DB 用、インターネットへの経路なし)
- RDS PostgreSQL 1 台(`db.t4g.micro`、シングル AZ、非公開)
  - マスターパスワードは RDS が生成し、Secrets Manager に保管する。
- セキュリティグループ 2 つ
  - 踏み台用: インバウンドなし。アウトバウンドは 443 と DB への 5432 だけ。
  - DB 用: 踏み台用セキュリティグループからの 5432 だけを許可する。
- 踏み台用の IAM ロールとインスタンスプロファイル
  - `AmazonSSMManagedInstanceCore` だけを付ける。

`bastion_enabled = true` のときだけ存在するものは次のとおりである。

- 踏み台の EC2 インスタンス 1 台(Amazon Linux 2023、`t4g.nano`、IMDSv2 必須)

通信の流れは次のとおりである。

```text
開発 PC --(HTTPS)--> Systems Manager <--(HTTPS)-- 踏み台 --(5432)--> RDS
```

踏み台の中の SSM Agent が Systems Manager へ接続しに行く。
開発 PC から踏み台へ直接つなぐ通信はないため、インバウンドを開ける必要がない。

### 踏み台から Systems Manager への経路の選び方

踏み台は Systems Manager のエンドポイントへ HTTPS で出ていく必要がある。
経路には 3 つの選択肢がある。

- (a) パブリックサブネットに置き、パブリック IP を付ける(この演習の既定)
  - 追加の課金はパブリック IPv4 アドレス 1 個分だけで、最も安い。
  - インバウンドルールが 0 件のため、外から踏み台へは入れない。
  - 踏み台がインターネットへ出られる点は残る(443 に絞っている)。
- (b) 隔離サブネットに置き、インターフェース型 VPC エンドポイントを使う
  - 踏み台をインターネットから完全に切り離せる。
  - エンドポイント 3 個がそれぞれ時間課金され、(a) より高い。
  - `bastion_use_vpc_endpoints = true` で切り替えられる(任意課題)。
- (c) プライベートサブネットに置き、NAT Gateway を使う
  - NAT Gateway の時間課金と通信量課金がかかる。
  - 踏み台 1 台のためだけに作るのは割に合わない。この演習では作らない。

短時間だけ立ち上げる学習用の踏み台では (a) で十分である。
組織の方針でパブリック IP を禁止している場合は (b) を選ぶ。

## 構成図

![開発 PC から踏み台経由で非公開の RDS に接続する構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
- `locals.tf`: 名前の prefix、DB 名、ユーザー名、エンドポイントの一覧を定義する。
- `variables.tf`: 踏み台の有無、経路の種類、インスタンスの種類などを定義する。
- `network.tf`: VPC、パブリックサブネット、隔離サブネット、ルートテーブルを定義する。
- `security.tf`: 踏み台用と DB 用のセキュリティグループとルールを定義する。
- `database.tf`: DB サブネットグループと RDS PostgreSQL を定義する。
- `bastion.tf`: AMI の参照、IAM ロール、インスタンスプロファイル、踏み台を定義する。
  - 踏み台の EC2 だけが `count` で条件付きになっている。
- `endpoints.tf`: 任意構成の VPC エンドポイントとそのセキュリティグループを定義する。
  - `bastion_use_vpc_endpoints = true` のときだけリソースが作られる。
- `outputs.tf`: 接続に必要な値と、ポートフォワード開始コマンドを出力する。
- `diagrams/architecture.drawio`: 構成図のソース。
- `images/architecture.png`: draw.io CLI で出力した画像。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。リージョンは「東京」にする。

1. VPC コンソールで VPC を作る(CIDR は `10.19.0.0/16`)。
   - DNS 解決と DNS ホスト名を有効にする。
2. サブネットを 3 つ作る。
   - パブリック用: `10.19.0.0/24`(1 つ目の AZ)
   - 隔離用: `10.19.10.0/24`(1 つ目の AZ)、`10.19.11.0/24`(2 つ目の AZ)
3. インターネットゲートウェイを作り、VPC にアタッチする。
4. ルートテーブルを 2 つ作る。
   - パブリック用: `0.0.0.0/0` をインターネットゲートウェイに向け、
     パブリック用サブネットに関連付ける。
   - 隔離用: ルートを追加せず、隔離用サブネット 2 つに関連付ける。
5. セキュリティグループを 2 つ作る(まず両方を空で作る)。
   - 踏み台用: インバウンドなし。既定のアウトバウンド(すべて許可)を消す。
   - DB 用: インバウンドなし。既定のアウトバウンドを消す。
6. セキュリティグループにルールを足す。
   - 踏み台用のアウトバウンド: HTTPS(443)を `0.0.0.0/0` へ。
   - 踏み台用のアウトバウンド: PostgreSQL(5432)を DB 用グループへ。
   - DB 用のインバウンド: PostgreSQL(5432)を踏み台用グループから。
7. RDS コンソールで DB サブネットグループを作り、隔離用サブネット 2 つを入れる。
8. RDS コンソールでデータベースを作る。
   - エンジンは PostgreSQL、インスタンスクラスは `db.t4g.micro` にする。
   - 単一の DB インスタンス(マルチ AZ ではない構成)を選ぶ。
   - 認証情報の管理は「AWS Secrets Manager で管理」を選ぶ。
   - 手順 1 の VPC と手順 7 のサブネットグループを選ぶ。
   - パブリックアクセスは「なし」、セキュリティグループは DB 用を選ぶ。
   - 最初のデータベース名に `practice` を入れる。
   - 自動バックアップと削除保護を無効にする。
9. IAM コンソールでロールを作る。
   - 信頼されたエンティティは AWS のサービスの EC2 を選ぶ。
   - 許可ポリシーは `AmazonSSMManagedInstanceCore` を選ぶ。
   - コンソールでは同じ名前のインスタンスプロファイルが自動で作られる。

ここまでが常に置いておく部分である。接続したいときに次を行う。

1. EC2 コンソールでインスタンスを起動する。
   - AMI は Amazon Linux 2023(64 ビット Arm)、タイプは `t4g.nano` にする。
   - キーペアは「なし」で進める。
   - ネットワークは手順 1 の VPC、パブリック用サブネットを選ぶ。
   - パブリック IP の自動割り当てを有効にする。
   - セキュリティグループは踏み台用を選ぶ。
   - 高度な詳細で、IAM インスタンスプロファイルに手順 9 のロールを選ぶ。
   - 同じく高度な詳細で、メタデータのバージョンを V2 のみにする。
2. Systems Manager コンソールの Fleet Manager を開く。
   - 数分待ち、インスタンスがマネージドノードとして表示されることを確認する。
3. 開発 PC から、後述の `aws ssm start-session` コマンドで接続する。
4. 使い終わったら EC2 コンソールでインスタンスを終了(削除)する。

## Terraform での実行手順

### 0. 開発 PC の準備

次のものを開発 PC に入れておく。

- AWS CLI(認証情報を設定済みであること)
- Session Manager プラグイン
  - AWS CLI とは別に入れる必要がある。入れ方は公式ドキュメントを参照する。
  - <https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html>
- `psql`(PostgreSQL のクライアント)
- `jq`(シークレットの JSON からパスワードを取り出すために使う)

```bash
aws --version
session-manager-plugin
psql --version
jq --version
```

`session-manager-plugin` は、正しく入っていればその旨のメッセージを表示する。

開発 PC の IAM ユーザー(またはロール)には、次の操作の権限が必要である。

- `ssm:StartSession`(踏み台のインスタンスと、使うドキュメントに対して)
- `ssm:TerminateSession`
- `secretsmanager:GetSecretValue`(DB のシークレットに対して)

### 1. 踏み台なしで作る

```bash
terraform init
terraform plan
terraform apply
```

RDS の作成に 10 分前後かかる。この時点では踏み台がなく、DB へ入る手段はない。

```bash
terraform output
```

`bastion_instance_id` と `ssm_port_forward_command` が出ないことを確認する。
値が null の output は一覧に表示されない。

### 2. 踏み台を立ち上げる

```bash
terraform plan -var bastion_enabled=true
terraform apply -var bastion_enabled=true
```

`plan` が `1 to add` で、DB に変更がないことを確認してから `apply` する。

起動後、SSM Agent が Systems Manager に登録されるまで 1〜2 分待つ。
次のコマンドが `Online` を返せば接続できる。

```bash
BASTION_ID="$(terraform output -raw bastion_instance_id)"

aws ssm describe-instance-information \
  --filters "Key=InstanceIds,Values=${BASTION_ID}" \
  --query 'InstanceInformationList[].PingStatus' --output text
```

### 3. ポートフォワードを開始する

output にそのまま実行できるコマンドが入っている。中身を見てから実行する。

```bash
terraform output -raw ssm_port_forward_command
```

中身は次の形である(見やすいように改行している)。

```bash
aws ssm start-session \
  --region ap-northeast-1 \
  --target <踏み台のインスタンス ID> \
  --document-name AWS-StartPortForwardingSessionToRemoteHost \
  --parameters '{"host":["<RDS のホスト名>"],
    "portNumber":["5432"],"localPortNumber":["15432"]}'
```

- `host`: 踏み台から見た接続先である。RDS のエンドポイントを指定する。
- `portNumber`: 接続先のポートである。
- `localPortNumber`: 開発 PC 側で待ち受けるポートである。

次のように実行する。

```bash
eval "$(terraform output -raw ssm_port_forward_command)"
```

`Waiting for connections...` と表示されたら、このターミナルは開いたままにする。
以降の手順は別のターミナルで行う。

### 4. パスワードを取得して接続する

別のターミナルを開き、このディレクトリで実行する。

```bash
export PGPASSWORD="$(aws secretsmanager get-secret-value \
  --secret-id "$(terraform output -raw db_secret_arn)" \
  --query SecretString --output text | jq -r .password)"

psql "host=localhost port=$(terraform output -raw local_port) \
  dbname=$(terraform output -raw db_name) \
  user=$(terraform output -raw db_username) sslmode=require"
```

シークレットには `username` と `password` が JSON で入っている。
パスワードは画面に表示せず、環境変数に入れてそのまま `psql` に渡す。

#### localhost 経由で接続するときの TLS の注意

RDS のサーバー証明書は RDS のエンドポイント名に対して発行されている。
`localhost` につなぐと名前が一致しないため、次のようになる。

- `sslmode=require`: 通信は暗号化されるが、接続先が本物かは検証しない。
- `sslmode=verify-full` と `host=localhost`: 名前の不一致で接続に失敗する。

検証まで行うには、`host` に RDS のエンドポイント名を、`hostaddr` に
`127.0.0.1` を指定する。実際の接続先は `hostaddr` になり、証明書の検証には
`host` の名前が使われる。ルート証明書は AWS が配布している。

```bash
curl -sSfo global-bundle.pem \
  https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem

psql "host=$(terraform output -raw db_address) hostaddr=127.0.0.1 \
  port=$(terraform output -raw local_port) \
  dbname=$(terraform output -raw db_name) \
  user=$(terraform output -raw db_username) \
  sslmode=verify-full sslrootcert=global-bundle.pem"
```

ダウンロードした `global-bundle.pem` はコミットしない。演習が終わったら消す。

### 5. セッションを閉じて踏み台を消す

1. `psql` を `\q` で終了する。
2. ポートフォワードのターミナルで `Ctrl+C` を押し、セッションを終了する。
3. 踏み台を消す。`bastion_enabled` の既定値は false のため、何も付けずに apply する。

```bash
unset PGPASSWORD
terraform plan
terraform apply
```

`plan` が `1 to destroy` で、DB に変更がないことを確認してから `apply` する。
次に接続したくなったら、手順 2 からやり直す。

### 任意課題: VPC エンドポイント経由にする

踏み台をパブリック IP なしで隔離サブネットに置く構成に切り替える。

```bash
terraform apply -var bastion_enabled=true -var bastion_use_vpc_endpoints=true
```

- `ssm`、`ssmmessages`、`ec2messages` のインターフェース型エンドポイントが作られる。
- 踏み台は置き場所が変わるため作り直される。
- 接続の手順 3〜5 は変わらない。経路が変わっても使い方は同じである。
- エンドポイントは時間課金のため、確認が終わったらすぐに踏み台ごと消す。
- この構成では踏み台からインターネットへ出られない。
  - SSM Agent の自動更新などに必要な S3 への経路は作っていない。

### ほかの方法

この演習では実装しないが、同じ目的を果たす方法がほかにもある。

- 踏み台を消さずに停止する
  - 停止中はインスタンスの料金が止まるが、EBS ボリュームの料金は続く。
  - 再開が速い代わりに、OS の更新が溜まっていく。
  - Terraform で毎回作り直せば、常に最新の AMI から起動できる。
- EC2 Instance Connect Endpoint
  - パブリック IP のないインスタンスへ SSH で入るための VPC エンドポイントである。
  - RDS へは、踏み台への SSH を経由してトンネルを張る形になる。
- ECS Exec
  - ECS のタスクを踏み台の代わりにする。
  - 同じ `AWS-StartPortForwardingSessionToRemoteHost` をタスクに対して使える。
  - すでに ECS でアプリを動かしている場合、EC2 を増やさずに済む。

## 確認

- 踏み台がない状態で、`terraform output` に踏み台関連の値が出ないこと。
- 踏み台を立ち上げる `plan` で、DB とセキュリティグループに差分が出ないこと。
- `psql` で接続し、次の SQL が結果を返すこと。

```sql
SELECT current_user, current_database(), version();
SELECT ssl, version FROM pg_stat_ssl WHERE pid = pg_backend_pid();
```

- 2 つ目の SQL で `ssl` が `t` になり、通信が暗号化されていること。
- DB が外から見えないことを確認する。次の値が `false` になる。

```bash
aws rds describe-db-instances \
  --query 'DBInstances[?DBName==`practice`].PubliclyAccessible'
```

- EC2 コンソールで踏み台のセキュリティグループを開き、
  インバウンドルールが 0 件であることを確認する。
- 踏み台を消したあと、ポートフォワードのコマンドが失敗すること。
- state にパスワードがないことを確認する。次のコマンドは何も出力しない。

```bash
terraform show -json | jq -r '.. | .password? // empty'
```

## 片付け

セッションを閉じてから実行する。踏み台の有無に関係なく、すべて消える。

```bash
terraform destroy
```

- RDS は最終スナップショットを取らずに削除される(`skip_final_snapshot`)。
- 自動バックアップも残らない。DB の中身は戻せない。
- RDS が作った Secrets Manager のシークレットは、DB の削除と一緒に消える。
- RDS の削除に数分かかる。

## コスト

時間課金のリソースを含む。作業が終わったら、その日のうちに `destroy` する。

- RDS インスタンス: 存在する間ずっと時間課金される。ストレージにも課金される。
  - 踏み台を消しても RDS の課金は止まらない。
- Secrets Manager のシークレット: 存在する間、シークレット 1 個分の料金がかかる。
- 踏み台の EC2: `bastion_enabled = true` の間だけ時間課金される。
  - EBS ボリュームも踏み台がある間だけ課金される。
- パブリック IPv4 アドレス: 既定の構成で、踏み台がある間だけ時間課金される。
- VPC エンドポイント: 任意課題の構成で、踏み台がある間だけ 3 個分が時間課金される。
- VPC、サブネット、ルートテーブル、インターネットゲートウェイ、
  セキュリティグループ、IAM ロールに料金はかからない。

金額は着手時に各サービスの料金ページで確認する。
