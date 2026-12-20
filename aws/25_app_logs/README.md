# 25_app_logs: アプリケーションログを CloudWatch Logs に集める

## 何の練習か

2 種類の実行環境からアプリケーションログを CloudWatch Logs に集め、検索する。

- Lambda のログ設定(`logging_config`)で、構造化ログ(JSON)とログレベルを扱う。
- EC2 上のログファイルを CloudWatch エージェントで収集する。
- ロググループを Terraform で先に作り、保持期間を管理する。
- `aws logs tail` と CloudWatch Logs Insights でログを読む。
- `templatefile` で、エージェントの設定ファイルとユーザーデータを組み立てる。

ログのレベルを検出して通知する仕組みは、`26_log_level_alert` で扱う。

### ロググループとログストリーム

- ロググループ: 保持期間、権限、検索の単位である。アプリケーションごとに 1 つ作る。
- ログストリーム: ロググループの中で、同じ発生源のログを時系列に並べたものである。
  - Lambda では、実行環境(関数のインスタンス)ごとに 1 つできる。
  - CloudWatch エージェントでは、設定した名前でできる。
    この演習ではインスタンス ID にする。
- 保持期間はロググループに設定する。
  - 設定しない場合は「失効しない」であり、ログが残り続けて保存料金がかかる。
  - Lambda やエージェントにロググループを作らせると、この状態になる。

## 作るもの

Lambda 側:

- ロググループ `/practice-terraform/25/lambda`(保持期間 7 日)
- IAM ロール(上のロググループへの書き込みだけを許可する)
- Lambda 関数(Python)
  - ログ形式は JSON、アプリケーションログとシステムログのレベルは `INFO` とする。
  - 関数 URL は作らない。`aws lambda invoke` で呼び出す。

EC2 側:

- ロググループ `/practice-terraform/25/ec2`(保持期間 7 日)
- VPC、パブリックサブネット 1 つ、インターネットゲートウェイ、ルートテーブル
  - NAT Gateway は作らない。
- セキュリティグループ(インバウンドなし、アウトバウンドは HTTPS のみ)
- IAM ロールとインスタンスプロファイル
  - `AmazonSSMManagedInstanceCore` と `CloudWatchAgentServerPolicy` を付ける。
- EC2 インスタンス 1 台(Amazon Linux 2023、arm64、`t4g.micro`)
  - SSH 鍵は使わず、Session Manager で接続する。IMDSv2 を必須にする。
  - ユーザーデータで、アプリケーションと CloudWatch エージェントを設定する。
  - `create_instance = false` にすると、インスタンスだけを作らない。

EC2 上のアプリケーションは、`/var/log/practice-app/app.log` に
30 秒ごとに `INFO` の JSON を 1 行追記するだけのものである。

2 つのアプリケーションは、同じキー(`timestamp`、`level`、`message`、`logger`)を
持つ JSON を出す。同じクエリで両方を検索できるようにするためである。

## 構成図

![Lambda と EC2 のログを CloudWatch Logs のロググループに集める構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と、AWS / archive provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
- `locals.tf`: 名前の prefix、ロググループ名、ログファイルのパスを定義する。
- `variables.tf`: ログレベル、保持期間、インスタンスの有無などの入力を定義する。
- `lambda.tf`: Lambda 用のロググループ、IAM ロール、関数とログ設定を定義する。
- `network.tf`: EC2 を置く VPC、サブネット、ルート、セキュリティグループを定義する。
- `ec2.tf`: EC2 用のロググループ、IAM ロール、インスタンスを定義する。
- `outputs.tf`: 関数名、インスタンス ID、2 つのロググループ名を出力する。
- `src/handler.py`: Lambda 関数のコード。イベントで指定したレベルのログを出す。
- `templates/cloudwatch_agent.json.tftpl`: CloudWatch エージェントの設定ファイルの
  テンプレート。収集するファイルと送り先のロググループを定義する。
- `templates/user_data.sh.tftpl`: ユーザーデータのテンプレート。
  アプリケーションの配置と、エージェントのインストール・起動を行う。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `build/handler.zip`: `apply` 時に `archive_file` が作る zip である。コミットしない。
- `diagrams/architecture.drawio`: 構成図のソース。
- `images/architecture.png`: draw.io CLI で出力した画像。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。リージョンは「東京」にする。

### Lambda 側の手順

1. CloudWatch の「ロググループ」でロググループを作る。
   名前を `/practice-terraform/25/lambda`、保持期間を 1 週間にする。
2. Lambda で関数を新規に作る。ランタイムは Python を選ぶ。
3. コードを `src/handler.py` の内容に置き換え、ハンドラを `handler.handler` にして
   デプロイする。
4. 関数の「設定」の「モニタリングおよび運用ツール」で、ログ設定を編集する。
   - ログ形式を JSON にする。
   - アプリケーションログレベルとシステムログレベルを INFO にする。
   - ロググループに、手順 1 で作ったロググループを指定する。
5. 関数の実行ロールを IAM で開き、手順 1 のロググループに対する
   `logs:CreateLogStream` と `logs:PutLogEvents` を許可する。

### EC2 側の手順

1. CloudWatch でロググループ `/practice-terraform/25/ec2` を作り、
   保持期間を 1 週間にする。
2. VPC を作る。パブリックサブネット 1 つ、インターネットゲートウェイ、
   `0.0.0.0/0` をインターネットゲートウェイに向けるルートを用意する。
3. インバウンドルールのないセキュリティグループを作る。
   アウトバウンドは HTTPS(443)だけを許可する。
4. IAM で、信頼されたエンティティを EC2 にしたロールを作る。
   `AmazonSSMManagedInstanceCore` と `CloudWatchAgentServerPolicy` を付ける。
5. EC2 でインスタンスを起動する。
   - AMI は Amazon Linux 2023(arm64)、タイプは `t4g.micro` にする。
   - キーペアは「なし」で進める。
   - 手順 2 のサブネットと手順 3 のセキュリティグループを選び、
     パブリック IP の自動割り当てを有効にする。
   - IAM インスタンスプロファイルに手順 4 のロールを選ぶ。
   - 高度な詳細で、メタデータのバージョンを「V2 のみ」にする。
6. Session Manager でインスタンスに接続し、次を手作業で行う。
   - `templates/user_data.sh.tftpl` と同じ内容で、アプリケーションを配置する。
   - `sudo dnf install -y amazon-cloudwatch-agent` でエージェントを入れる。
   - `templates/cloudwatch_agent.json.tftpl` と同じ内容の設定ファイルを置く。
     `${...}` の部分は実際の値に置き換える。
   - `amazon-cloudwatch-agent-ctl` の `fetch-config` で設定を読み込ませて起動する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- インスタンスの起動後、ユーザーデータの完了までに数分かかる。
- EC2 を使わずに Lambda 側だけを試す場合は、次のようにする。

```bash
terraform apply -var 'create_instance=false'
```

## 確認

以降のコマンドは、次の変数を使う。Session Manager での接続には、
AWS CLI の Session Manager プラグインが必要である。

```bash
FN=$(terraform output -raw lambda_function_name)
LAMBDA_LG=$(terraform output -raw lambda_log_group_name)
EC2_LG=$(terraform output -raw ec2_log_group_name)
INSTANCE_ID=$(terraform output -raw ec2_instance_id)
```

### Lambda のログを出す

イベントの `level` で、出すログのレベルを指定する。

```bash
invoke() {
  aws lambda invoke --function-name "$FN" \
    --cli-binary-format raw-in-base64-out \
    --payload "$1" /dev/stdout
}

invoke '{"message": "order accepted", "order_id": "order-0001"}'
invoke '{"level": "WARNING", "message": "retrying"}'
invoke '{"level": "ERROR", "message": "payment failed"}'
invoke '{"level": "CRITICAL", "message": "database unreachable"}'
invoke '{"exception": true, "message": "boom"}'
```

別のターミナルでログを流し続けておくと、届く様子が見える。

```bash
aws logs tail "$LAMBDA_LG" --follow --format short
```

- 1 件のログが 1 つの JSON になっていることを確認する。
  - `timestamp`、`level`、`message`、`logger`、`requestId` が付く。
  - `extra` で渡した `order_id` が、同じ階層のキーとして付く。
  - `exception` を指定した呼び出しでは、`stackTrace` や `errorType` が付く。
- `level` には Python のレベル名(`WARNING`、`CRITICAL`)がそのまま入る。
  関数の設定で使う名前(`WARN`、`FATAL`)とは異なる点に注意する。
- コード内の `logger.debug()` のログが届いていないことを確認する。
  関数のアプリケーションログレベルが `INFO` であるためである。
- レベルを変えて、届くログが変わることを確認する。

```bash
terraform apply -var 'application_log_level=DEBUG'
terraform apply -var 'application_log_level=ERROR'
```

- `system_log_level` を `WARN` にすると、呼び出しの開始や `REPORT` に相当する
  システムログが届かなくなる。

### EC2 のログを出す

`INFO` のログは 30 秒ごとに自動で書き込まれる。まず届いていることを確認する。

```bash
aws logs tail "$EC2_LG" --follow --format short
```

`ERROR` と `CRITICAL` は、インスタンスに接続して手で書き込む。

```bash
aws ssm start-session --target "$INSTANCE_ID"
```

```bash
sudo /usr/local/bin/practice-app-log ERROR "payment failed"
sudo /usr/local/bin/practice-app-log CRITICAL "database unreachable"
tail -n 5 /var/log/practice-app/app.log
```

- 書き込んだ行が、数秒後に `aws logs tail` の出力に現れることを確認する。
- ログストリーム名がインスタンス ID になっていることを確認する。

```bash
aws logs describe-log-streams --log-group-name "$EC2_LG" \
  --query 'logStreams[].logStreamName'
```

### ログが届かないとき

インスタンスに接続して、次の順に調べる。

```bash
# ユーザーデータが最後まで実行されたか
sudo tail -n 30 /var/log/cloud-init-output.log

# アプリケーションが動いているか
systemctl status practice-app.service

# エージェントが動いているか("status": "running" になる)
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -m ec2 -a status

# エージェント自身のログ(権限や通信のエラーが出る)
sudo tail -n 30 \
  /opt/aws/amazon-cloudwatch-agent/logs/amazon-cloudwatch-agent.log

# 設定ファイルの検証結果(エージェントが起動しないとき)
sudo cat \
  /opt/aws/amazon-cloudwatch-agent/logs/configuration-validation.log
```

- Session Manager で接続できない場合は、起動直後でないか、ロールに
  `AmazonSSMManagedInstanceCore` が付いているかを確認する。

### CloudWatch Logs Insights で検索する

コンソールの CloudWatch で「Logs Insights」を開き、2 つのロググループを選んで
クエリを実行する。JSON のキーは、そのままフィールドとして使える。

新しい順に一覧する。

```text
fields @timestamp, @log, level, logger, message
| sort @timestamp desc
| limit 20
```

`ERROR` 以上だけを取り出す。

```text
fields @timestamp, @logStream, level, message, order_id
| filter level in ["ERROR", "CRITICAL"]
| sort @timestamp desc
```

レベルごとの件数を、ロググループ別に数える。

```text
stats count(*) as entries by @log, level
```

- Lambda のシステムログには `level` がないため、`level` が空の行にまとまる。

CLI で実行する場合は、クエリを開始してから結果を取りに行く。

```bash
QUERY_ID=$(aws logs start-query \
  --log-group-names "$LAMBDA_LG" "$EC2_LG" \
  --start-time $(($(date +%s) - 3600)) --end-time $(date +%s) \
  --query-string 'stats count(*) as entries by @log, level' \
  --query queryId --output text)

aws logs get-query-results --query-id "$QUERY_ID"
```

### 保持期間を確認する

```bash
aws logs describe-log-groups \
  --log-group-name-prefix /practice-terraform/25/ \
  --query 'logGroups[].[logGroupName,retentionInDays]' --output table
```

- 2 つとも `7` になっていることを確認する。
- `-var 'log_retention_in_days=1'` で `apply` し、値が変わることを確認する。

### この先の話題

この演習では扱わないが、集めたログの使い道として次がある。

- サブスクリプションフィルター: 条件に合うログを Lambda や Kinesis などに
  リアルタイムで渡す。
- S3 へのエクスポート: 長期保存や別の分析基盤のために、ログを S3 に書き出す。

## 片付け

```bash
terraform destroy
```

- ロググループは Terraform が管理しているため、ログごと削除される。
- インスタンスはロググループより先に削除される。
  エージェントが、消えたロググループを作り直さないようにするためである。
- 削除後、ロググループが残っていないことを確認する。

```bash
aws logs describe-log-groups \
  --log-group-name-prefix /practice-terraform/25/
```

## コスト

- CloudWatch Logs: 取り込んだログの量と、保存しているログの量に応じてかかる。
  - この演習のログは 30 秒に 1 行程度であり、量はごくわずかである。
  - Logs Insights は、クエリがスキャンしたログの量に応じてかかる。
- EC2 インスタンス: 起動している時間に応じてかかる。
- パブリック IPv4 アドレス: インスタンスに付いている時間に応じてかかる。
- EBS ボリューム: インスタンスのルートボリュームの容量に応じてかかる。
- Lambda: 呼び出し回数と実行時間に応じてかかる。手で数回呼ぶだけである。
- VPC、サブネット、IAM ロール、空のロググループには料金がかからない。

時間課金の EC2 を含むため、作業が終わったらその日のうちに `destroy` する。
