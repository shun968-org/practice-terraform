# 13_budgets: 予算アラートを Slack に通知する

## 何の練習か

AWS Budgets で月次のコスト予算を作り、しきい値を超えたら Slack に通知する。

- `aws_budgets_budget` で予算と通知のしきい値を定義する。
- SNS トピックポリシーで、AWS Budgets からの発行を許可する。
- `depends_on` で、参照だけでは表せない作成順序を明示する。
- `count` と変数の `validation` で、リソースの作成を切り替える。

通知の経路は `12_alarm_slack` と同じで、SNS トピックと
Amazon Q Developer in chat applications(旧 AWS Chatbot)を使う。

## 作るもの

- 月次のコスト予算(既定の上限は 10 USD、アカウント全体が対象)
  - 実績が上限の 80% を超えたら通知する。
  - 月末の着地予測が上限の 100% を超えたら通知する。
- SNS トピックとトピックポリシー
- Slack チャンネル設定と、そのチャンネルロール(IAM ロール)
  - `create_slack_channel_configuration` が `true`(既定)のときだけ作る。

### 前提: Slack ワークスペースの認可

`12_alarm_slack` の README の「前提: Slack ワークスペースの認可」と同じである。
済ませていない場合は、先にその手順を行う。認可はアカウントで 1 回だけでよい。

### 制約: 1 つのチャンネルに作れる設定は 1 つ

同じ AWS アカウントでは、1 つの Slack チャンネルに設定を 1 つしか作れない。
`12_alarm_slack` が同じチャンネルに設定を作成済みだと、`apply` は失敗する。
次のいずれかで対応する。

- 方法 A: `12_alarm_slack` を先に `destroy` する。
- 方法 B: 別の Slack チャンネルの ID を指定する。
- 方法 C: このディレクトリでは設定を作らず、`12_alarm_slack` の設定に
  このトピックを追加する。手順は「Terraform での実行手順」に書く。

1 つの設定には複数の SNS トピックを紐付けられる。
実際の運用では、方法 C のようにチャンネルごとに設定を 1 つ持つ形になる。

## 構成図

![AWS Budgets の予算アラートを SNS 経由で Slack に通知する構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョンと `default_tags`)を定義する。
- `variables.tf`: 予算の上限、Slack の ID、
  Slack チャンネル設定を作るかどうかを変数として定義する。
- `terraform.tfvars.example`: `terraform.tfvars` のひな形である。
- `locals.tf`: 名前の prefix を定義する。
- `main.tf`: SNS トピック、Budgets からの発行を許可するポリシー、予算を定義する。
- `chatbot.tf`: Slack チャンネル設定とチャンネルロールを定義する。
- `outputs.tf`: 予算名、トピックの ARN、Slack チャンネル設定の ARN を出力する。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。

1. リージョンを「東京」にし、SNS のコンソールで標準トピックを作る。
   - 暗号化は有効にしない。
   - アクセスポリシーに、`budgets.amazonaws.com` からの
     `SNS:Publish` を許可するステートメントを加える。
   - 条件で、発行元を自アカウントの予算に絞る。
2. Amazon Q Developer in chat applications のコンソールを開く。
3. 認可済みのワークスペースを選び、新しいチャンネルの設定を作る。
   - 通知先の Slack チャンネル、チャンネルロール、ガードレールを指定する。
   - 通知の設定で、リージョンに東京、トピックに手順 1 のトピックを選ぶ。
   - 同じチャンネルの設定がすでにある場合は、その設定にトピックを追加する。
4. 請求とコスト管理のコンソールで「予算」を開き、予算を作る。
   - 予算タイプにコスト予算を選ぶ。
   - 期間を月次にし、予算額を入力する。
   - アラートを 2 つ追加する(実績 80%、予測 100%)。
   - それぞれの通知先に、手順 1 の SNS トピックの ARN を指定する。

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

### 方法 C: 12_alarm_slack の設定を使う場合

1. このディレクトリの `terraform.tfvars` で、設定の作成を無効にする。
   Slack の ID 2 つは指定しなくてよい。

   ```hcl
   create_slack_channel_configuration = false
   ```

2. このディレクトリで `apply` し、トピックの ARN を控える。

   ```bash
   terraform apply
   terraform output -raw sns_topic_arn
   ```

3. `12_alarm_slack` の `terraform.tfvars` に、控えた ARN を追記する。

   ```hcl
   additional_sns_topic_arns = [
     "<控えた ARN>",
   ]
   ```

4. `12_alarm_slack` のディレクトリで `apply` する。
   - `plan` の差分が、Slack チャンネル設定の `sns_topic_arns` の変更だけで
     あることを確認する。

## 確認

```bash
export AWS_REGION=ap-northeast-1
terraform output
```

### 予算を確認する

- 請求とコスト管理のコンソールで「予算」を開く。
- 作成した予算に、アラートが 2 つ設定されていることを確認する。

CLI でも確認できる。

```bash
ACCOUNT_ID=$(aws sts get-caller-identity \
  --query Account --output text)
aws budgets describe-notifications-for-budget \
  --account-id "$ACCOUNT_ID" \
  --budget-name "$(terraform output -raw budget_name)"
```

### 通知経路を確かめる

予算のアラートは、実際に料金がしきい値を超えるまで発行されない。
先に、トピックから Slack までの経路だけを確かめる。
任意の文字列を発行しても Slack には表示されないため、
カスタム通知の形式で発行する。

```bash
aws sns publish \
  --topic-arn "$(terraform output -raw sns_topic_arn)" \
  --message '{"version":"1.0","source":"custom",
    "content":{"description":"13_budgets test"}}'
```

- Slack のチャンネルに `13_budgets test` が届くことを確認する。

### 予算のアラートを実際に発行させる(任意)

今月の利用料金がすでに発生している場合は、上限を料金より小さくすると
アラートの条件を満たせる。

```bash
terraform apply -var budget_limit_usd=0.01
```

- 予算の評価は即時ではない。通知が届くまで数時間かかることがある。
- 確認できたら、変数を外して `apply` し直す。

## 片付け

```bash
terraform destroy
```

- 方法 C を使った場合は、先に `12_alarm_slack` 側を片付ける。
  - `additional_sns_topic_arns` を消して `apply` するか、`destroy` する。
  - その後に、このディレクトリを `destroy` する。

## コスト

- AWS Budgets は、予算の数や種類によって課金の有無が変わる。
  着手時に公式の料金ページで確認する。
- SNS は発行と配信の数に対する従量課金である。
- Amazon Q Developer in chat applications の利用自体に追加料金はかからない。

時間課金のリソースはない。
予算は監視として役立つため、残しておく選択もある。
残す場合は、上限と通知先を自分の用途に合わせて見直す。
