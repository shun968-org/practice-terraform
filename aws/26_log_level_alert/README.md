# 26_log_level_alert: 一定レベル以上のログを検出して通知する

## 何の練習か

アプリケーションが ERROR や CRITICAL などのログを出したときに、
それを検出して SNS で通知する。2 つの方式を作り、違いを比べる。

- メトリクスフィルターでログの件数をメトリクスにし、アラームで監視する。
- 「あるレベル以上」を、レベルの並びのリストと変数から組み立てる。
  - `index`、`slice`、`formatlist`、`join` でフィルターパターンを生成する。
  - `validation` で変数の値を制限する。
- ERROR は件数のしきい値、CRITICAL は 1 件で即時、と重大度で扱いを分ける。
- `default_value` と `treat_missing_data` が、アラームの状態にどう効くかを知る。
- サブスクリプションフィルターと Lambda で、ログ本文を通知に含める。

## 作るもの

- アプリケーション役の Lambda 関数(Python)、実行ロール、ロググループ
  - 呼び出し時のペイロードで指定したレベルのログを出す。関数 URL は作らない。
- SNS トピックとトピックポリシー
  - メールのサブスクリプション(変数 `notification_email` を渡したときだけ)
- 方式 1: メトリクスフィルターとアラーム
  - `min_level`(既定は `ERROR`)以上のログを数えるフィルターとアラーム
    - `alarm_period` 秒(既定 60)に `alarm_threshold` 件(既定 3)以上で
      `ALARM` にする。
  - `CRITICAL` だけを数えるフィルターとアラーム
    - 60 秒に 1 件以上で `ALARM` にする。
- 方式 2: サブスクリプションフィルターと通知用の Lambda 関数
  - 方式 1 と同じパターンに一致したログを関数に渡し、本文を SNS に発行する。
  - フィルターは変数 `enable_log_forwarding`(既定 `true`)で切り替える。

### アプリケーションが出すログの形

`src/app.py` は、次の形の JSON を 1 行で `print` する。

```json
{"timestamp": "2026-01-01T00:00:00.000+00:00", "level": "ERROR",
 "message": "sample log (1/3)", "request_id": "<リクエスト ID>"}
```

上の例は紙面の都合で折り返している。実際は 1 行で、1 行が 1 件のログになる。

- `level` は `DEBUG` / `INFO` / `WARNING` / `ERROR` / `CRITICAL` の
  いずれかである(大文字)。
- フィルターパターンは、この `level` キーだけを見る。
- 同じロググループには Lambda 自身の `START` / `END` / `REPORT` の行も入る。
  これらは JSON ではないため、パターンには一致しない。

Lambda には、ログを JSON にする組み込みの機能(`log_format = "JSON"`)もある。
この演習では使わず、関数のログ形式は `Text` にして自分で JSON を出す。
理由は次のとおりである。

- 組み込みの JSON 形式は、`logging` モジュールの出力を Lambda が JSON にする。
  キー名は Lambda が決める(`timestamp`、`level`、`message`、`requestId` など)。
- 組み込みの JSON 形式ではレベルによる絞り込みが働き、既定では INFO 未満の
  ログが CloudWatch Logs に送られない。
- 自分で `print` すれば、キー名とレベルの値を自分で決められる。
  フィルターパターンと出力の対応を、コードを見て確かめられる。

### フィルターパターン

`locals.tf` で、レベルのリストと `min_level` からパターンを組み立てる。

- `min_level = "ERROR"` のとき:
  `{ $.level = "ERROR" || $.level = "CRITICAL" }`
- `min_level = "WARNING"` のとき: 上に `$.level = "WARNING"` の条件が加わる。
- CRITICAL 用: `{ $.level = "CRITICAL" }`

JSON のログに対するパターンは、全体を `{ }` で囲む。
`$.level` で JSON のキーを指し、`||` で条件を OR でつなぐ。
文字列の比較では大文字と小文字が区別される。

### 2 つの方式の違い

- 方式 1(メトリクスフィルター + アラーム)
  - 件数を集計して判定する。状態が変わったときだけ通知するため、
    エラーが大量に出ても通知は増えない。
  - 通知に含まれるのはアラーム名や件数で、ログ本文は含まれない。
  - 集計と評価を待つため、通知までに数分かかる。
- 方式 2(サブスクリプションフィルター + Lambda)
  - ログ本文、レベル、ロググループ、ログストリーム、時刻を通知に含められる。
  - 一致したログが届くたびに通知するため、検出から通知までが速い。
  - エラーが大量に出ると通知も大量になる。この演習の関数は、
    1 回の呼び出しで届いた複数のログを 1 通にまとめるだけである。
  - しきい値(件数)による判定はしない。

通知用の関数が自分自身を呼び続けることがないよう、次のようにしている。

- サブスクリプションフィルターは、アプリケーションのロググループにだけ付ける。
- 通知用の関数は別のロググループに書く。そのロググループにはフィルターを付けない。
- 通知用の関数のロールは、アプリケーションのロググループに書き込めない。

どちらの方式も、通知先は同じ SNS トピックである。
Slack に通知したい場合は、`12_alarm_slack` の方法でトピックを Slack につなぐ。

### ほかの選択肢

CloudWatch には、ほかにもログを監視する機能がある。この演習では扱わない。

- ログアラーム: CloudWatch Logs Insights のクエリを定期的に実行し、
  集計結果をしきい値と比べるアラームである。メトリクスフィルターを必要としない。
- ログ異常検出: ロググループのログのパターンを学習し、普段と違うログを検出する。

## 構成図

![ログを 2 つの方式で検出し SNS に通知する構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS / archive provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョンと `default_tags`)を定義する。
- `variables.tf`: レベルの下限、アラームの期間としきい値、保持期間、
  通知先のメールアドレス、方式 2 の切り替えを変数として定義する。
- `terraform.tfvars.example`: `terraform.tfvars` のひな形である。
- `locals.tf`: 名前の prefix、レベルのリスト、そこから組み立てる
  フィルターパターン、メトリクスの名前、アラームの通知先を定義する。
- `main.tf`: アプリケーション役の Lambda 関数、実行ロール、ロググループを定義する。
- `sns.tf`: SNS トピック、CloudWatch からの発行を許可するポリシー、
  メールのサブスクリプションを定義する。
- `alarms.tf`: 方式 1 のメトリクスフィルター 2 つとアラーム 2 つを定義する。
- `notifier.tf`: 方式 2 の通知用の Lambda 関数、実行ロール、ロググループ、
  Logs からの呼び出し許可、サブスクリプションフィルターを定義する。
- `outputs.tf`: フィルターパターン、関数名、ロググループ名、アラーム名、
  トピックの ARN などを出力する。
- `src/app.py`: アプリケーション役の関数のコードである。
  指定されたレベルの JSON のログを、指定された件数だけ出す。
- `src/notifier.py`: 通知用の関数のコードである。
  Logs から渡されたデータを展開し、読みやすい形にして SNS に発行する。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

`apply` すると `build/app.zip` と `build/notifier.zip` が作られる。
`.gitignore` 済みである。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。リージョンは「東京」にする。

1. SNS のコンソールで、標準トピックを作る。
   - アクセスポリシーに、`cloudwatch.amazonaws.com` からの
     `SNS:Publish` を許可するステートメントを加える。
   - 条件で、発行元を自アカウントのアラームに絞る。
   - メールで受け取る場合は、プロトコルに E メールを選んで
     サブスクリプションを作り、届いた確認メールで承認する。
2. Lambda のコンソールで、アプリケーション役の関数を作る。
   - ランタイムは Python を選び、コードに `src/app.py` の内容を貼り付ける。
   - ハンドラーは、貼り付けたファイル名に合わせて設定する。
3. CloudWatch のコンソールで、手順 2 の関数のロググループを開く。
   - 保持期間を 1 週間にする。
   - ロググループがまだない場合は、関数を 1 回テスト実行すると作られる。
4. ロググループのメトリクスフィルターのタブで、フィルターを 2 つ作る。
   - 1 つ目のパターン: `{ $.level = "ERROR" || $.level = "CRITICAL" }`
   - 2 つ目のパターン: `{ $.level = "CRITICAL" }`
   - どちらもメトリクス値は 1、デフォルト値は 0 にする。
   - 名前空間とメトリクス名は任意である。2 つのフィルターで別の名前にする。
   - パターンの入力画面でサンプルのログを使い、一致するかを試せる。
5. 手順 4 のフィルターを選び、それぞれアラームを作る。
   - 1 つ目: 統計は合計、期間は 1 分、しきい値は 3 以上にする。
   - 2 つ目: 統計は合計、期間は 1 分、しきい値は 1 以上にする。
   - どちらも欠落データは「しきい値を超えていない」として扱う。
   - 通知先には、アラーム状態と OK 状態の両方に手順 1 のトピックを指定する。
6. Lambda のコンソールで、通知用の関数を作る。
   - コードに `src/notifier.py` の内容を貼り付ける。
   - 環境変数 `TOPIC_ARN` に、手順 1 のトピックの ARN を設定する。
   - 実行ロールに、手順 1 のトピックへの `sns:Publish` を許可する。
7. 手順 3 のロググループのサブスクリプションフィルターのタブで、
   Lambda を宛先とするフィルターを作る。
   - 宛先に手順 6 の関数を選ぶ。
   - パターンは、手順 4 の 1 つ目と同じものにする。
   - 通知用の関数のロググループには、フィルターを作らない。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

メールで通知を受け取る場合は、先に変数ファイルを用意する。
受け取らない場合は、この手順を飛ばしてよい。

```bash
cp terraform.tfvars.example terraform.tfvars
```

`terraform.tfvars` を開き、`notification_email` を自分のアドレスに書き換える。
`terraform.tfvars` は `.gitignore` 済みで、コミットされない。

```bash
terraform init
terraform plan
terraform apply
```

- `plan` の出力の `Changes to Outputs` で、`alert_filter_pattern` が
  意図したパターンになっていることを確認する。
- `apply` の後、メールアドレスを指定した場合は確認メールが届く。
  メール内のリンクで承認するまで、通知は届かない。

メールアドレスを指定しない場合も、アラームの状態と通知用の関数のログで
動作を確認できる。

## 確認

以降のコマンドは AWS CLI(バージョン 2)を使う。リージョンは東京を指定しておく。

```bash
export AWS_REGION=ap-northeast-1
FN=$(terraform output -raw app_function_name)
LOG_GROUP=$(terraform output -raw app_log_group_name)
NS=$(terraform output -raw metric_namespace)
terraform output alert_filter_pattern
terraform output alarm_names
```

ログを出すための関数を、シェルに定義しておく。
第 1 引数がレベル、第 2 引数が件数である。

```bash
emit() {
  aws lambda invoke --function-name "$FN" \
    --cli-binary-format raw-in-base64-out \
    --payload "{\"level\":\"$1\",\"count\":$2}" \
    /dev/stdout
}
```

### パターンを待たずに試す

`test-metric-filter` は、パターンとサンプルのログを渡して一致を調べる。
リソースを作らずに、その場で結果が返る。

```bash
aws logs test-metric-filter \
  --filter-pattern "$(terraform output -raw alert_filter_pattern)" \
  --log-event-messages \
    '{"level":"INFO","message":"a"}' \
    '{"level":"ERROR","message":"b"}' \
    '{"level":"CRITICAL","message":"c"}' \
    'REPORT RequestId: 0000 Duration: 1.00 ms'
```

- `matches` に、ERROR と CRITICAL の 2 件だけが返ることを確認する。
- `critical_filter_pattern` でも同じように試し、1 件だけ返ることを確認する。

### 1. INFO を出す(何も起きない)

```bash
emit INFO 5
aws logs tail "$LOG_GROUP" --since 5m
```

- ログに `"level": "INFO"` の行が 5 件あることを確認する。
- アラームは `OK` のままで、通知も届かない。
- 数分後にメトリクスを見ると、値が 0 のデータポイントがある。
  ログは届いたが一致しなかった期間に、`default_value` の 0 が発行されている。

メトリクスは次のコマンドで確認する。`date` の書き方は macOS のものである。
Linux では `-v-15M` を `-d '-15 min'` に置き換える。

```bash
aws cloudwatch get-metric-statistics \
  --namespace "$NS" --metric-name AlertLevelLogCount \
  --start-time "$(date -u -v-15M +%Y-%m-%dT%H:%M:%SZ)" \
  --end-time "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --period 60 --statistics Sum \
  --query 'sort_by(Datapoints,&Timestamp)[].[Timestamp,Sum]' \
  --output table
```

アラームの状態は次のコマンドで確認する。

```bash
aws cloudwatch describe-alarms \
  --alarm-name-prefix practice-terraform-26- \
  --query 'MetricAlarms[].[AlarmName,StateValue]' \
  --output table
```

`apply` の直後は `INSUFFICIENT_DATA` で、最初の評価の後に `OK` になる。

### 2. しきい値より少ない ERROR を出す

```bash
emit ERROR 2
```

- メトリクスの合計は 2 で、しきい値の 3 に届かない。アラームは `OK` のままである。
- 方式 2 の通知は届く。件数に関係なく、一致したログが届くたびに通知するためである。
  - メールには、ログ本文、レベル、ロググループ、ログストリーム、時刻が含まれる。
  - メールを設定していない場合は、通知用の関数のログで呼び出しを確認する。

```bash
aws logs tail "$(terraform output -raw notifier_log_group_name)" \
  --since 5m
```

集計の期間は分の境界で区切られる。次の手順に進む前に、2 分ほど待つ。
続けて実行すると、同じ期間に合算されることがある。

### 3. しきい値以上の ERROR を出す

```bash
emit ERROR 5
```

- 数分以内に `practice-terraform-26-alert-level-count` が `ALARM` になる。
- アラームの通知が届く。通知にはアラーム名や理由が含まれ、ログ本文は含まれない。
- 方式 2 の通知も届く。こちらにはログ本文が含まれる。
- そのまま待つと、アラームは `OK` に戻り、復旧の通知が届く。
  - ログが届かない期間は欠落データになり、`notBreaching` の指定で正常と扱われる。
  - 戻るまでの時間は、期間(60 秒)より長い。欠落があるとき、CloudWatch は
    評価期間より広い範囲から実データを探すためである。

状態の変化の履歴は、次のコマンドで確認する。

```bash
aws cloudwatch describe-alarm-history \
  --alarm-name practice-terraform-26-alert-level-count \
  --history-item-type StateUpdate \
  --query 'AlarmHistoryItems[].[Timestamp,HistorySummary]' \
  --output table
```

### 4. CRITICAL を 1 件出す

```bash
emit CRITICAL 1
```

- 1 件だけで `practice-terraform-26-critical` が `ALARM` になる。
- CRITICAL は `min_level` 以上でもあるため、件数のメトリクスにも 1 が加わる。
  しきい値の 3 には届かないため、件数のアラームは `OK` のままである。
- 方式 2 の通知も届く。

### 遅延の目安

- ログが CloudWatch Logs に届くまでは、通常は数秒である。
- 方式 2 の通知は、ログが届いてから間もなく発行される。
- 方式 1 は、メトリクスの集計とアラームの評価を待つため、
  ログが出てから `ALARM` になるまでに 1〜数分かかる。
- `OK` に戻るまでは、さらに数分かかる。
- メトリクスフィルターは、作成した後に届いたログだけを数える。

### レベルの下限を WARNING に変える

```bash
terraform plan -var 'min_level=WARNING'
```

`plan` の差分で、次の点を確認する。

- メトリクスフィルター(`alert`)の `pattern` に、
  `$.level = "WARNING"` の条件が加わる。
- サブスクリプションフィルターの `filter_pattern` も同じように変わる。
- 件数のアラームは、`alarm_description` の文言だけが変わる。
- CRITICAL 用のフィルターとアラームには差分がない。
- 出力の `alert_filter_pattern` と `alert_levels` が変わる。
- いずれも作り直しではなく、変更(`~`)として表示される。

`apply` した後、`emit WARNING 3` でアラームが `ALARM` になることを確認する。

`min_level` にリストにない値を渡すと、`validation` のエラーになる。

```bash
terraform plan -var 'min_level=FATAL'
```

### 方式 2 を無効にする

```bash
terraform plan -var 'enable_log_forwarding=false'
```

- サブスクリプションフィルターだけが削除対象になることを確認する。

## 片付け

```bash
terraform destroy
```

- ロググループも Terraform で管理しているため、ログごと削除される。
- メトリクスフィルターが発行したメトリクスのデータは、削除できない。
  新しいデータが発行されなくなると、一定期間の後に自動で消える。
- 承認前のメールのサブスクリプションは、`destroy` しても AWS 側に残ることがある。
  承認しなければ、数日で自動的に消える。

## コスト

- CloudWatch Logs は、取り込んだログの量と保管量に対して課金される。
- メトリクスフィルターが発行するメトリクスは、カスタムメトリクスとして課金される。
  この演習では 2 つである。
- CloudWatch アラームは、アラームの数と存在した時間に応じて課金される。
- Lambda は、呼び出し回数と実行時間に対する従量課金である。
  方式 2 では、一致したログが届くたびに通知用の関数が呼び出される。
- SNS は、発行と配信の数に対する従量課金である。

この演習の使用量はごくわずかである。
アラームとカスタムメトリクスは置いておくだけで課金が続くため、
確認が終わったら `destroy` する。
