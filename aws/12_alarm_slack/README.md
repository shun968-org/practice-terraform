# 12_alarm_slack: CloudWatch アラームを Slack に通知する

## 何の練習か

CloudWatch アラームの状態変化を、SNS トピックを経由して Slack に通知する。

- CloudWatch アラームでメトリクスを監視する。
- SNS トピックポリシーで、AWS サービスからの発行を許可する。
- Amazon Q Developer in chat applications で SNS トピックと Slack をつなぐ。
- `count` を使い、変数が渡されたときだけリソースを作る。

Amazon Q Developer in chat applications は、旧称を AWS Chatbot という。
Terraform のリソース名や IAM のサービスプリンシパルは `chatbot` のままである。

## 作るもの

- 監視対象のワークロード(`11_sqs` と同じ考え方の小さな構成)
  - SQS のメインキューと DLQ
  - Lambda 関数(Python)と実行ロール、ロググループ
  - イベントソースマッピング
- SNS トピックとトピックポリシー
- CloudWatch アラーム
  - DLQ 滞留: DLQ にメッセージが 1 件以上ある。
  - Lambda エラー: 関数が 1 分間に 1 回以上エラーになった。
  - ALB 5xx: ALB が 5xx を返した(変数 `alb_arn_suffix` を渡したときだけ作る)。
- Slack チャンネル設定と、そのチャンネルロール(IAM ロール)

通知の流れは次のとおりである。

1. アラームの状態が `ALARM` または `OK` に変わる。
2. CloudWatch が SNS トピックにメッセージを発行する。
3. トピックを購読している Slack チャンネル設定が、Slack に投稿する。

`11_sqs` との違いは次の 2 点である。

- Lambda は失敗時に例外を送出する。例外で終わった呼び出しだけが
  `Errors` メトリクスに数えられるためである。
- バッチサイズを 1 にし、1 件の失敗がほかのメッセージを巻き込まないようにする。

### 前提: Slack ワークスペースの認可

Slack ワークスペースの認可は Terraform ではできない。
`apply` の前に、コンソールで 1 回だけ次の作業を行う。

1. Slack のワークスペースに Amazon Q Developer のアプリを追加する。
   - ワークスペースの管理者による承認が必要な場合がある。
2. AWS コンソールで Amazon Q Developer in chat applications を開く。
3. チャットクライアントに Slack を選び、設定を始める。
4. Slack の認可画面に移る。対象のワークスペースを選び、許可する。
5. コンソールに戻り、ワークスペースの詳細に表示されるワークスペース ID を控える。
   - これが `slack_team_id` である(`T` で始まる)。
6. Slack で通知先のチャンネルを開き、`/invite @Amazon Q` でアプリを招待する。
7. チャンネルのリンクをコピーし、末尾のチャンネル ID を控える。
   - これが `slack_channel_id` である(`C` で始まる)。

チャンネルの設定そのものは Terraform で作るため、コンソールでは作らない。

## 構成図

![CloudWatch アラームを SNS 経由で Slack に通知する構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS / archive provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョンと `default_tags`)を定義する。
- `variables.tf`: Slack の ID、監視する ALB、追加の SNS トピックを変数として定義する。
- `terraform.tfvars.example`: `terraform.tfvars` のひな形である。
- `locals.tf`: 名前の prefix、Lambda のタイムアウト、アラームの通知先を定義する。
- `main.tf`: 監視対象のワークロード(SQS、DLQ、Lambda、
  イベントソースマッピング)を定義する。
- `sns.tf`: SNS トピックと、CloudWatch からの発行を許可するポリシーを定義する。
- `alarms.tf`: 3 つの CloudWatch アラームを定義する。
- `chatbot.tf`: Slack チャンネル設定とチャンネルロールを定義する。
- `outputs.tf`: アラーム名、キューの URL、関数名、トピックの ARN などを出力する。
- `src/consumer.py`: Lambda 関数のコードである。`FAIL` を含む本文で例外を送出する。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

`apply` すると `build/consumer.zip` が作られる。`.gitignore` 済みである。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。
先に「前提: Slack ワークスペースの認可」を済ませておく。

1. `11_sqs` の手順で、メインキュー、DLQ、Lambda 関数、トリガーを作る。
   - 最大受信数は 2、バッチサイズは 1 にする。
   - 関数のコードは、このディレクトリの `src/consumer.py` を使う。
2. SNS のコンソールで、標準トピックを作る。
   - アクセスポリシーに、`cloudwatch.amazonaws.com` からの
     `SNS:Publish` を許可するステートメントを加える。
   - 条件で、発行元を自アカウントのアラームに絞る。
3. Amazon Q Developer in chat applications のコンソールを開く。
4. 認可済みのワークスペースを選び、新しいチャンネルの設定を始める。
   - 設定名を入力する。
   - 通知先の Slack チャンネルを選ぶ。
   - チャンネルロールを選び、テンプレートから IAM ロールを作る。
     ポリシーテンプレートは通知用の権限(Notification permissions)を選ぶ。
   - チャンネルガードレールに `CloudWatchReadOnlyAccess` を選ぶ。
   - 通知の設定で、リージョンに東京、トピックに手順 2 のトピックを選ぶ。
5. CloudWatch のコンソールでアラームを作る。次の内容で 2 つ作る。
   - SQS の `ApproximateNumberOfMessagesVisible`(DLQ)が 0 より大きい。
   - Lambda の `Errors`(手順 1 の関数)が 0 より大きい。
   - どちらも期間は 1 分、欠落データは「しきい値を超えていない」として扱う。
   - 通知先には、アラーム状態と OK 状態の両方に手順 2 のトピックを指定する。
6. ALB がある場合は、同じ要領で `HTTPCode_ELB_5XX_Count` のアラームを作る。

## Terraform での実行手順

AWS の認証情報を設定し、Slack の認可を済ませたうえで、このディレクトリで実行する。

```bash
cp terraform.tfvars.example terraform.tfvars
```

`terraform.tfvars` を開き、`slack_team_id` と `slack_channel_id` を書き換える。
`terraform.tfvars` は `.gitignore` 済みで、コミットされない。

```bash
terraform init
terraform plan
terraform apply
```

- `plan` で、ALB のアラームが作成対象に含まれないことを確認する。

### ALB の 5xx も監視する場合

`08_alb_lambda` などの ALB が存在するときは、ARN サフィックスを渡す。
ARN サフィックスは、ALB の ARN の `loadbalancer/` より後ろの部分である。
Terraform では `aws_lb` の `arn_suffix` 属性で取得できる。

```bash
terraform apply \
  -var 'alb_arn_suffix=app/<ALB の名前>/<ID>'
```

- `plan` の差分で、アラームが 1 つ増えることを確認する。

## 確認

以降のコマンドは AWS CLI を使う。リージョンは東京を指定しておく。

```bash
export AWS_REGION=ap-northeast-1
QUEUE_URL=$(terraform output -raw queue_url)
terraform output alarm_names
```

### 通知経路だけを先に確かめる

アラームの状態を手動で書き換えると、メトリクスを待たずに通知を確認できる。

```bash
aws cloudwatch set-alarm-state \
  --alarm-name practice-terraform-12-lambda-errors \
  --state-value ALARM \
  --state-reason 'manual test'
```

- Slack のチャンネルにアラームの通知が届くことを確認する。
- 次の評価でアラームは `OK` に戻り、復旧の通知も届く。

届かない場合は、次の点を確認する。

- チャンネルに Amazon Q のアプリを招待しているか。
- SNS のコンソールで、トピックに HTTPS のサブスクリプションがあるか。

### 実際に障害を起こす

失敗するメッセージを送る。

```bash
aws sqs send-message --queue-url "$QUEUE_URL" \
  --message-body 'hello FAIL'
```

- 関数が例外で終わり、数分以内に Lambda エラーのアラームが `ALARM` になる。
- 約 30 秒後に再試行され、2 回失敗したメッセージは DLQ に移る。
- DLQ 滞留のアラームが `ALARM` になる。
  - しばらく使われていないキューのメトリクスは、反映が遅れることがある。
    10 分以上かかる場合もある。
- それぞれの通知が Slack に届くことを確認する。

アラームの状態は次のコマンドでも確認できる。

```bash
aws cloudwatch describe-alarms \
  --alarm-name-prefix practice-terraform-12- \
  --query 'MetricAlarms[].[AlarmName,StateValue]' \
  --output table
```

### 復旧させる

DLQ を空にすると、DLQ 滞留のアラームが `OK` に戻る。

```bash
aws sqs purge-queue --queue-url "$(terraform output -raw dlq_url)"
```

- Lambda エラーのアラームは、エラーのない状態が続くと自動で `OK` に戻る。
- 復旧の通知が Slack に届くことを確認する。

## 片付け

```bash
terraform destroy
```

- `13_budgets` のトピックを `additional_sns_topic_arns` で追加している場合は、
  このディレクトリを先に `destroy` する。
- Slack ワークスペースの認可は Terraform の管理外のため残る。
  不要になったら、コンソールでワークスペースの設定を削除する。

## コスト

- CloudWatch アラームは、アラームの数と存在した時間に応じて課金される。
- SQS はリクエスト数に対する従量課金である。
  イベントソースマッピングのポーリングもリクエストとして数えられる。
- Lambda は呼び出し回数と実行時間に対する従量課金である。
- SNS は発行と配信の数に対する従量課金である。
- CloudWatch Logs は取り込んだログの量と保管量に対して課金される。
- Amazon Q Developer in chat applications の利用自体に追加料金はかからない。
  連携先のサービス(SNS や CloudWatch)の料金だけがかかる。

この演習の使用量はごくわずかである。
アラームとポーリングは置いておくだけで課金が続くため、確認が終わったら `destroy` する。
