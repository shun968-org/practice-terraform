# 11_sqs: SQS、DLQ、Lambda コンシューマーを作る

## 何の練習か

キューにたまったメッセージを Lambda で処理し、失敗したメッセージを
デッドレターキュー(DLQ)に退避する構成を作る。

- イベントソースマッピングで SQS と Lambda をつなぐ。
- redrive ポリシーで、失敗し続けたメッセージを DLQ に移す。
- キューの可視性タイムアウトと Lambda のタイムアウトの関係を知る。
- 部分バッチ応答で、失敗したメッセージだけを再試行させる。

## 作るもの

- SQS キュー 2 つ(メインキューと DLQ)
- DLQ の redrive 許可ポリシー(退避元をメインキューに限定する)
- Lambda 関数(Python)と実行ロール、ロググループ
- イベントソースマッピング(メインキュー → Lambda)

メッセージの流れは次のとおりである。

1. メインキューにメッセージを送る。
2. Lambda サービスがキューをポーリングし、関数にバッチで渡す。
3. 関数が成功を返したメッセージは、キューから削除される。
4. 失敗したメッセージはキューに残り、可視性タイムアウトの後に再び配信される。
5. 受信回数が `maxReceiveCount`(既定 3)を超えたメッセージは DLQ に移る。

関数は本文に `FAIL` を含むメッセージだけを失敗させる。

### 可視性タイムアウトと Lambda のタイムアウト

受信されたメッセージは、可視性タイムアウトの間だけほかの受信者から隠れる。
この時間が Lambda のタイムアウトより短いと、処理中のメッセージが再配信される。
そのため可視性タイムアウトは Lambda のタイムアウト以上にする必要がある。
AWS は 6 倍以上を推奨している。ここでは Lambda を 5 秒、キューを 30 秒にする。

## 構成図

![SQS のメインキュー、DLQ、Lambda コンシューマーの構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS / archive provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョンと `default_tags`)を定義する。
- `variables.tf`: DLQ に移すまでの受信回数(`max_receive_count`)を定義する。
- `locals.tf`: 名前の prefix と Lambda のタイムアウトを定義する。
- `main.tf`: メインキュー、DLQ、redrive ポリシー、redrive 許可ポリシーを定義する。
- `lambda.tf`: Lambda 関数、実行ロール、ロググループ、
  イベントソースマッピングを定義する。
- `outputs.tf`: キューの URL、関数名、ロググループ名を出力する。
- `src/consumer.py`: Lambda 関数のコードである。部分バッチ応答を返す。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

`apply` すると `build/consumer.zip` が作られる。`.gitignore` 済みである。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。

1. リージョンを「東京」にし、SQS のコンソールを開く。
2. 標準キューを作る。これを DLQ にする。メッセージ保持期間を 14 日にする。
3. 標準キューをもう 1 つ作る。これをメインキューにする。
   - 可視性タイムアウトを 30 秒にする。
   - デッドレターキューの設定を有効にし、手順 2 のキューを選ぶ。
   - 最大受信数を 3 にする。
4. DLQ の設定を編集し、redrive 許可ポリシーでメインキューだけを許可する。
5. Lambda のコンソールで、Python ランタイムの関数を新規に作る。
   - コードに `src/consumer.py` の内容を貼り付けてデプロイする。
   - ハンドラ名をコードのファイル名と関数名に合わせる。
   - タイムアウトを 5 秒にする。
6. 関数の実行ロールに、メインキューに対する次の権限を追加する。
   - `sqs:ReceiveMessage`、`sqs:DeleteMessage`、`sqs:GetQueueAttributes`
7. 関数にトリガーを追加する。ソースに SQS を選び、メインキューを指定する。
   - バッチサイズを 10 にする。
   - バッチ項目の失敗を報告する設定を有効にする。

コンソールで関数を作ると、実行ロールとロググループは自動で作られる。
Terraform ではこれらも明示的に定義している。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

DLQ に移すまでの回数を変える場合は、変数を指定する。

```bash
terraform apply -var max_receive_count=2
```

## 確認

以降のコマンドは AWS CLI を使う。リージョンは東京を指定しておく。

```bash
export AWS_REGION=ap-northeast-1
QUEUE_URL=$(terraform output -raw queue_url)
DLQ_URL=$(terraform output -raw dlq_url)
LOG_GROUP=$(terraform output -raw log_group_name)
```

### 成功するメッセージ

```bash
aws sqs send-message --queue-url "$QUEUE_URL" \
  --message-body 'hello'
aws logs tail "$LOG_GROUP" --since 5m
```

- ログに `OK ... receive_count=1 body=hello` が 1 回だけ出ることを確認する。

### 失敗するメッセージ

```bash
aws sqs send-message --queue-url "$QUEUE_URL" \
  --message-body 'hello FAIL'
aws logs tail "$LOG_GROUP" --follow
```

- ログに `NG ... receive_count=1` が出ることを確認する。
- 約 30 秒(可視性タイムアウト)ごとに `receive_count` が 2、3 と増える。
- 3 回目の後はログが止まる。`Ctrl+C` で `tail` を終える。

4 回目の受信を試みた時点で、メッセージは DLQ に移る。
DLQ の件数と中身を確認する。件数の反映には少し時間がかかる。

```bash
aws sqs get-queue-attributes --queue-url "$DLQ_URL" \
  --attribute-names ApproximateNumberOfMessages
aws sqs receive-message --queue-url "$DLQ_URL"
```

- `ApproximateNumberOfMessages` が `1` になることを確認する。
- `receive-message` で本文 `hello FAIL` のメッセージが取れることを確認する。

### 設定の確認

- Lambda のコンソールで関数を開き、トリガーに SQS があることを確認する。
- SQS のコンソールでメインキューを開き、デッドレターキューの設定を確認する。

## 片付け

```bash
terraform destroy
```

キューにメッセージが残っていても、キューごと削除される。

## コスト

- SQS はリクエスト数に対する従量課金である。
  - イベントソースマッピングは、メッセージがなくてもキューをポーリングし続ける。
    このポーリングもリクエストとして数えられる。
- Lambda は呼び出し回数と実行時間に対する従量課金である。
- CloudWatch Logs は取り込んだログの量と保管量に対して課金される。

時間課金のリソースはない。この演習の使用量はごくわずかである。
ポーリングが続くため、確認が終わったら `destroy` する。
