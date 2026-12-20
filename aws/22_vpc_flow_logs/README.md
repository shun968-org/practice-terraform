# 22_vpc_flow_logs: VPC フローログを CloudWatch Logs と S3 に出力する

## 何の練習か

VPC フローログを 2 つの出力先に出し、通信の記録を読めるようにする。

- フローログの出力先ごとの権限の違いを知る。
  - CloudWatch Logs: フローログのサービスが引き受ける IAM ロールを使う。
  - S3: IAM ロールを使わず、バケットポリシーでログ配信サービスを許可する。
- `traffic_type`、`max_aggregation_interval`、`log_format` の意味を知る。
- 小さな EC2 で通信を発生させ、ACCEPT と REJECT の記録を読む。
- CloudWatch Logs Insights でログを検索する。
- `count` による条件付き作成と、`one()` による出力を復習する。

### フローログの基本

- フローログは VPC、サブネット、ネットワークインターフェイス(ENI)の単位で作れる。
  - この演習は VPC 単位で作り、VPC 内のすべての ENI を対象にする。
- 記録するのは送信元、宛先、ポート、プロトコル、バイト数などのメタデータである。
  - パケットの中身(ペイロード)を記録するフィールドはない。
- 通信の経路の外で収集されるため、スループットや遅延に影響しない。
- 作成後は設定と書式を変更できない。変える場合は削除して作り直す。
  - Terraform では、引数を変えるとフローログの置き換えになる。

### フローログに記録されない通信

公式ドキュメントが挙げているもののうち、この演習に関係するものを示す。

- インスタンスから Amazon DNS サーバへの通信
- インスタンスメタデータ(`169.254.169.254`)との通信
- Amazon Time Sync Service(`169.254.169.123`)との通信
- DHCP の通信
- ARP の通信
- デフォルトの VPC ルーターの予約 IP アドレスへの通信

全体は [Flow log limitations][limitations] を参照する。

## 作るもの

- VPC 1 つ(`10.22.0.0/16`)、パブリックサブネット 1 つ、IGW、ルートテーブル
  - NAT Gateway は作らない。
- CloudWatch Logs 向けのフローログ(`enable_cloudwatch_logs` で切り替える)
  - ロググループ(保持期間 1 日)
  - フローログ用の IAM ロールとインラインポリシー
  - 書式はデフォルト書式
- S3 向けのフローログ(`enable_s3` で切り替える)
  - S3 バケット(`force_destroy = true`)とバケットポリシー
  - 書式はカスタム書式(デフォルト書式に 8 フィールドを足したもの)
- 通信を発生させる EC2 1 台(`create_instance` で切り替える)
  - Amazon Linux 2023(arm64)、`t4g.micro`、IMDSv2 必須
  - SSM Session Manager で接続する。SSH 鍵は使わない。
  - `python3` の簡易 Web サーバが `open_port`(デフォルト 80)で待ち受ける。
  - セキュリティグループとインスタンスプロファイル

セキュリティグループは、ACCEPT と REJECT の両方を作りやすい形にしている。

- インバウンド: `open_port` だけを `allowed_cidr` から許可する。
- アウトバウンド: TCP 443 だけを許可する(SSM の通信に必要である)。
- それ以外の通信は REJECT として記録される。

### 2 つの出力先の違い

- CloudWatch Logs
  - 権限: IAM ロール(信頼先は `vpc-flow-logs.amazonaws.com`)
  - 届くまで: 通常 5 分ほど
  - 向いている用途: Logs Insights での検索、メトリクスフィルター
- S3
  - 権限: バケットポリシー(許可先は `delivery.logs.amazonaws.com`)
  - 届くまで: 通常 10 分ほど(5 分間隔でファイルが置かれる)
  - 向いている用途: 長期保管、Athena での集計

配信はベストエフォートであり、上の時間より遅れることがある。

### 権限についての補足

- IAM ロールのポリシーは、公式ドキュメントの例より絞っている。
  - 公式の例は 5 つのアクションを `Resource: "*"` で許可する。
  - この演習はロググループを Terraform が作るため `logs:CreateLogGroup` を外す。
  - 書き込みのアクションは、この演習のロググループだけに絞る。
- S3 のバケットポリシーは Terraform で明示している。
  - フローログの作成者がバケットを所有し、バケットポリシーの読み書き権限を持つ場合、
    AWS が同じ内容のポリシーを自動で付ける。
  - 自動で付く場合は、既存のバケットポリシーが上書きされる点に注意する。

## 構成図

![VPC フローログを CloudWatch Logs と S3 に出力する構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
- `locals.tf`: 名前の prefix と、S3 向けフローログのカスタム書式を定義する。
- `network.tf`: VPC、IGW、パブリックサブネット、ルートテーブルを定義する。
- `flow_logs.tf`: フローログと、その出力先を定義する。
  - CloudWatch Logs 向け: ロググループ、IAM ロール、ポリシー、フローログ
  - S3 向け: バケット、パブリックアクセスブロック、バケットポリシー、フローログ
- `compute.tf`: 通信を発生させる EC2 を定義する。
  - AMI の参照、セキュリティグループ、IAM ロール、インスタンスプロファイルを含む。
- `variables.tf`: 入力変数(許可する CIDR、出力先の切り替え、書式の設定)を定義する。
- `outputs.tf`: フローログの ID、ロググループ名、バケット名、EC2 の情報を出力する。
- `terraform.tfvars.example`: `allowed_cidr` の記入例である。
  - `terraform.tfvars` にコピーして使う。`terraform.tfvars` はコミットしない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。
リージョンは「東京」にする。

### ネットワークと EC2

1. VPC のコンソールで VPC(`10.22.0.0/16`)を作る。
2. パブリックサブネット(`10.22.0.0/24`)を 1 つ作る。
3. インターネットゲートウェイを作り、VPC にアタッチする。
4. ルートテーブルに `0.0.0.0/0` → インターネットゲートウェイのルートを足し、
   サブネットに関連付ける。
5. セキュリティグループを作る。
   - インバウンド: TCP 80 を自分のグローバル IP(`/32`)から許可する。
   - アウトバウンド: 既定の「すべて許可」を消し、TCP 443 だけを許可する。
6. IAM のコンソールで EC2 用のロールを作る。
   - 信頼するサービスは EC2、ポリシーは `AmazonSSMManagedInstanceCore` とする。
7. EC2 のコンソールでインスタンスを起動する。
   - AMI は Amazon Linux 2023(arm64)、タイプは `t4g.micro` とする。
   - キーペアは「なし」にする。
   - 上で作ったサブネットとセキュリティグループを選び、パブリック IP を有効にする。
   - IAM インスタンスプロファイルに上で作ったロールを選ぶ。
   - メタデータのバージョンは「V2 のみ」にする。
   - ユーザーデータに、ポート 80 で待ち受ける Web サーバの起動処理を書く。

### CloudWatch Logs 向けのフローログ

1. CloudWatch のコンソールでロググループを作り、保持期間を 1 日にする。
2. IAM のコンソールでポリシーを作る。
   - `logs:CreateLogStream`、`logs:PutLogEvents`、`logs:DescribeLogStreams` を
     上のロググループに対して許可する。
   - `logs:DescribeLogGroups` を許可する。
3. IAM のコンソールでロールを作る。
   - 信頼されたエンティティは「カスタム信頼ポリシー」を選ぶ。
   - Principal を `"Service": "vpc-flow-logs.amazonaws.com"` にする。
   - 上で作ったポリシーを付ける。
4. VPC のコンソールで VPC を選び、「フローログ」タブからフローログを作る。
   - フィルターは「すべて」、最大集約間隔は「1 分」にする。
   - 送信先は CloudWatch Logs にし、上のロググループとロールを選ぶ。
   - ログレコードの形式は AWS のデフォルト形式にする。

### S3 向けのフローログ

1. S3 のコンソールでバケットを作る(設定はデフォルトのままでよい)。
2. VPC のコンソールで、同じ VPC にもう 1 つフローログを作る。
   - フィルターと最大集約間隔は上と同じにする。
   - 送信先は S3 バケットにし、バケットの ARN を入力する。
   - ログレコードの形式はカスタム形式にし、追加のフィールドを選ぶ。
   - ログファイル形式はテキスト、Hive 互換の prefix と時間単位の分割は無効にする。
3. バケットの「アクセス許可」を開き、バケットポリシーが自動で付いたことを確認する。

片付けるときは、フローログ、EC2、ロググループ、バケット(中身を空にしてから)、
IAM ロールとポリシー、VPC の順に削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

まず、開発 PC のグローバル IP を調べて `terraform.tfvars` に書く。

```bash
curl https://checkip.amazonaws.com
cp terraform.tfvars.example terraform.tfvars
# terraform.tfvars の allowed_cidr を <調べた IP>/32 に書き換える
```

```bash
terraform init
terraform plan
terraform apply
```

変数で次の切り替えができる。

- `traffic_type`: `ALL`(デフォルト)、`ACCEPT`、`REJECT` のどれを記録するか。
- `max_aggregation_interval`: 最大の集約間隔(秒)。`60`(デフォルト)または `600`。
  - AWS 側のデフォルトは 600 秒である。確認を早くするため 60 秒にしている。
  - Nitro ベースのインスタンスの ENI は、指定にかかわらず 1 分以下になる。
- `enable_cloudwatch_logs` / `enable_s3`: 出力先ごとの有効・無効。
- `create_instance`: EC2 を作るかどうか。

```bash
# 例: 拒否された通信だけを記録する(フローログは作り直しになる)
terraform apply -var 'traffic_type=REJECT'
```

## 確認

### 1. 通信を発生させる

開発 PC から、許可された通信と拒否される通信を送る。

```bash
IP=$(terraform output -raw instance_public_ip)

# ACCEPT: セキュリティグループで許可したポート(80)
curl -m 5 "http://$IP/"

# REJECT: 許可していないポート(8080 と 22)。タイムアウトすれば想定どおりである
curl -m 5 "http://$IP:8080/"
nc -vz -w 5 "$IP" 22
```

次に、SSM Session Manager でインスタンスに入る。
開発 PC に AWS CLI と Session Manager プラグインが必要である。
コンソールの EC2 の「接続」から Session Manager を選んでもよい。

```bash
aws ssm start-session --target "$(terraform output -raw instance_id)"
```

インスタンスの中から、外向きの通信を送る。

```bash
# ACCEPT: アウトバウンドで許可した 443
curl -m 5 -s -o /dev/null -w '%{http_code}\n' https://aws.amazon.com/

# REJECT: アウトバウンドで許可していない 80。タイムアウトすれば想定どおりである
curl -m 5 http://example.com/
```

パブリック IP には、インターネット上のスキャンによる通信も届く。
そのため、何もしなくても REJECT の記録は増えていく。

### 2. 記録が届くのを待つ

- 集約間隔(最大 1 分)のあと、CloudWatch Logs には通常 5 分ほどで届く。
- S3 には通常 10 分ほどで届く。
- フローログを作った直後は、通信が発生するまで何も出力されない。

```bash
aws logs tail "$(terraform output -raw log_group_name)" --since 15m
```

ロググループの中には、ENI ごとにログストリームが作られる。

### 3. デフォルト書式の 1 レコードを読む

CloudWatch Logs に届くレコードは、空白区切りの 14 フィールドである。
次は説明用の例である(値は実際のものではない)。

```text
2 123456789012 eni-0abc1234def567890 203.0.113.10 10.22.0.25
 51234 80 6 5 420 1766200000 1766200058 ACCEPT OK
```

実際は 1 行である。左から順に次の意味になる。

1. `version`: フローログのバージョン。デフォルト書式は `2` である。
2. `account-id`: ENI を所有する AWS アカウント ID
3. `interface-id`: 通信を記録した ENI の ID
4. `srcaddr`: 送信元アドレス
5. `dstaddr`: 宛先アドレス。ENI 宛ての通信では、常にプライベート IP になる。
6. `srcport`: 送信元ポート
7. `dstport`: 宛先ポート
8. `protocol`: IANA のプロトコル番号(`6` は TCP、`17` は UDP、`1` は ICMP)
9. `packets`: 集約間隔の中で転送されたパケット数
10. `bytes`: 集約間隔の中で転送されたバイト数
11. `start`: 最初のパケットを受け取った時刻(Unix 秒)
12. `end`: 最後のパケットを受け取った時刻(Unix 秒)
13. `action`: `ACCEPT` または `REJECT`
    - セキュリティグループやネットワーク ACL で許可されなかった通信が `REJECT` になる。
14. `log-status`: `OK`、`NODATA`(通信なし)、`SKIPDATA`(一部を記録できず)

読むときの注意点は次のとおりである。

- 宛先にはパブリック IP ではなく `instance_private_ip` の値が出る。
- 1 つの接続は、行き(PC → EC2)と帰り(EC2 → PC)の別々のレコードになる。
- 上の例は「PC の 51234 番ポートから EC2 の 80 番ポートへの TCP が許可された」と読む。

### 4. CloudWatch Logs Insights で検索する

コンソールの CloudWatch で「Logs Insights」を開き、ロググループを選んで実行する。
デフォルト書式のフローログは、フィールドが自動で認識される。
使えるフィールド名は `srcAddr`、`dstAddr`、`srcPort`、`dstPort`、`protocol`、
`packets`、`bytes`、`action`、`interfaceId`、`logStatus` などである。

拒否された通信の送信元アドレス上位 10 件を出す。

```text
filter action = "REJECT"
| stats count(*) as rejected by srcAddr
| sort rejected desc
| limit 10
```

宛先ポートごとに、許可と拒否の件数とバイト数を集計する。

```text
stats count(*) as flows, sum(bytes) as totalBytes by dstPort, action
| sort flows desc
| limit 20
```

開発 PC との通信だけを時系列で並べる(アドレスは自分のものに置き換える)。

```text
fields @timestamp, srcAddr, srcPort, dstAddr, dstPort, protocol, action
| filter srcAddr = "203.0.113.10" or dstAddr = "203.0.113.10"
| sort @timestamp desc
| limit 50
```

カスタム書式のフローログを CloudWatch Logs に出した場合は自動認識に頼れない。
その場合は `parse` コマンドで `@message` からフィールドを取り出す。

### 5. S3 のオブジェクトを見る

オブジェクトは次のキーに置かれる。日付は UTC である。

```text
AWSLogs/<アカウント ID>/vpcflowlogs/ap-northeast-1/<年>/<月>/<日>/
```

ファイル名は次の形式で、Gzip で圧縮されたテキストである。

```text
<アカウント ID>_vpcflowlogs_ap-northeast-1_<フローログ ID>_
<YYYYMMDD>T<HHmm>Z_<ハッシュ>.log.gz
```

実際は 1 つの名前である。一覧を出し、1 つを展開して中身を見る。

```bash
BUCKET=$(terraform output -raw s3_bucket_name)
PREFIX=$(terraform output -raw s3_log_prefix)

aws s3 ls "s3://$BUCKET/$PREFIX/" --recursive

# <キー> は上の一覧に出たキーに置き換える
aws s3 cp "s3://$BUCKET/<キー>" - | gunzip | head
```

S3 向けはカスタム書式のため、デフォルトの 14 フィールドの後ろに次が続く。

- `vpc-id` / `subnet-id` / `instance-id`: ENI が属する VPC、サブネット、インスタンス
- `tcp-flags`: TCP フラグのビットマスク(SYN は `2`、SYN-ACK は `18`、FIN は `1`)
- `pkt-srcaddr` / `pkt-dstaddr`: パケット本来の送信元と宛先
- `flow-direction`: ENI から見た向き(`ingress` または `egress`)
- `traffic-path`: 外向き通信が通る経路(`8` はインターネットゲートウェイ経由)

追加したフィールドのうち最も新しいものがバージョン 5 のため、`version` は `5` になる。

S3 のログを SQL で集計したい場合は Athena を使う。
手順は [Query flow logs using Amazon Athena][athena] を参照する。

### 6. Terraform 側の確認

```bash
terraform state list
terraform output
```

- コンソールの VPC の「フローログ」タブに、2 つのフローログが表示されることを確認する。
- S3 バケットの「アクセス許可」で、バケットポリシーの内容を確認する。

## 片付け

```bash
terraform destroy
```

- S3 バケットは `force_destroy = true` のため、ログが残っていても削除される。
- ロググループも Terraform が管理しているため、ログごと削除される。
- EC2 とパブリック IP は時間課金のため、作業したその日のうちに `destroy` する。

## コスト

- フローログ: 出力したログの量に応じて、取り込みと保管の料金がかかる。
  - CloudWatch Logs と S3 のどちらに出しても、Vended Logs としての料金がかかる。
  - 2 つの出力先に出すと、同じ通信を 2 回分記録することになる。
- CloudWatch Logs Insights: クエリがスキャンしたデータ量に応じて料金がかかる。
- S3: 保管したオブジェクトの量とリクエスト数に応じて料金がかかる。
- EC2: 起動している間、時間単位で料金がかかる。
- パブリック IPv4 アドレス: 割り当てている間、時間単位で料金がかかる。
- VPC、サブネット、IGW、セキュリティグループ、IAM ロールに料金はかからない。

この演習の通信量では、ログの料金はわずかである。
ただし EC2 とパブリック IPv4 は放置すると増え続けるため、その日のうちに片付ける。
具体的な単価は、着手時に各サービスの料金ページで確認する。

[limitations]: https://docs.aws.amazon.com/vpc/latest/userguide/flow-logs-limitations.html
[athena]: https://docs.aws.amazon.com/vpc/latest/userguide/flow-logs-athena.html
