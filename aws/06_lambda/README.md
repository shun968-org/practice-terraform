# 06_lambda: Lambda 関数を関数 URL で公開する

## 何の練習か

Python の Lambda 関数を 1 つ作り、関数 URL で HTTPS から呼び出す。

- `archive_file` でソースコードを zip に固め、Lambda にデプロイする。
- `aws_iam_policy_document` で IAM ポリシーを HCL として書く。
- 信頼ポリシー(誰がロールを使えるか)と権限ポリシー(何ができるか)を区別する。
- ロググループを Terraform で管理し、保持期間を決める。
- リソースベースポリシー(`aws_lambda_permission`)で呼び出し元を許可する。

## 作るもの

- Lambda 関数 1 つ(Python、`practice-terraform-06-hello`)
- Lambda の実行ロールと、ログ書き込みだけを許可するインラインポリシー
- CloudWatch Logs のロググループ(保持期間 7 日)
- 関数 URL(認証なし)と、その公開に必要な呼び出し権限 2 つ

関数 URL は認証なし(`authorization_type = "NONE"`)で作る。
URL を知っていれば誰でも呼び出せるため、演習が終わったら必ず `destroy` する。

## 構成図

![利用者が関数 URL で Lambda を呼び出し、ログを CloudWatch Logs に残す構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と provider(aws、archive)のバージョン制約を定義する。
- `providers.tf`: AWS provider のリージョンと `default_tags` を定義する。
- `locals.tf`: 関数名を定義する。関数とロググループの両方から参照する。
- `main.tf`: zip の作成、ロググループ、Lambda 関数、関数 URL、呼び出し権限を定義する。
- `iam.tf`: 実行ロール、信頼ポリシー、ログ書き込みの権限ポリシーを定義する。
- `variables.tf`: ログの保持日数を変数として定義する。
- `outputs.tf`: 関数名、関数 URL、ロググループ名、ロールの ARN を出力する。
- `src/handler.py`: Lambda 関数の本体である。JSON の挨拶を返す。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `build/hello.zip`: `archive_file` が作る zip である。
  - `plan` や `apply` のたびに生成される。コミットしない。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。

1. AWS マネジメントコンソールにサインインし、リージョンを「東京」にする。
2. サービス検索で「Lambda」を開き、関数の作成を始める。
3. 一から作成する方法を選び、関数名を入力し、ランタイムに Python を選ぶ。
4. アーキテクチャに arm64 を選ぶ。
5. 実行ロールは、基本的な Lambda アクセス権限で新しいロールを作る設定にする。
6. 詳細設定で関数 URL を有効にし、認証タイプに `NONE` を選ぶ。
7. 関数を作成する。
8. コードエディタで `src/handler.py` の内容を貼り付け、デプロイする。
9. ランタイム設定のハンドラを `handler.handler` に合わせる。
   - コンソールが作るファイル名は `lambda_function.py` のため、
     ファイル名を変えない場合は `lambda_function.handler` にする。
10. 関数の設定画面に表示される関数 URL をブラウザで開く。
11. CloudWatch のロググループ一覧で `/aws/lambda/<関数名>` を開く。
    保持期間が「失効しない」になっているため、7 日に変更する。

コンソールは次のものを自動で作る。Terraform ではすべて自分で定義する。

- 実行ロールと、ログ書き込みを許可するポリシー
- 関数 URL を公開するためのリソースベースポリシー
- ロググループ(初回実行時に作られ、保持期間は無期限になる)

片付けるときは、関数、ロググループ、IAM ロールをそれぞれ削除する。
関数を削除しても、ロググループと IAM ロールは残る。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `init`: aws と archive の 2 つの provider をダウンロードする。
- `plan`: `7 to add` になることを確認する。
  - data source(`archive_file`、`aws_iam_policy_document`)は数に含まれない。
- `apply`: 確認に `yes` と答えると作成する。

ログの保持日数を変える場合は、変数を指定する。

```bash
terraform apply -var="log_retention_in_days=3"
```

## 確認

```bash
curl "$(terraform output -raw function_url)"
```

- `{"message": "Hello from Lambda"}` が返ることを確認する。
  - 作成直後は 403 が返ることがある。その場合は少し待って再実行する。

```bash
aws logs tail "$(terraform output -raw log_group_name)"
aws lambda get-policy \
  --function-name "$(terraform output -raw function_name)"
```

- `logs tail` で、`handler.py` の `print` の出力が記録されていることを確認する。
- `get-policy` で、関数のリソースベースポリシーを確認する。
  - `lambda:InvokeFunctionUrl` と `lambda:InvokeFunction` の両方がある。
  - AWS provider も関数 URL の作成時に同じ内容のステートメントを自動で追加する。
    そのため、`FunctionURLAllow` で始まる ID のステートメントも並ぶ。
- `src/handler.py` のメッセージを書き換えて `terraform plan` を実行する。
  - `source_code_hash` が変わり、関数だけが `update in-place` になることを確認する。

## 片付け

```bash
terraform destroy
```

関数 URL は認証なしで公開されているため、確認が終わったらすぐに実行する。
ロググループも Terraform で管理しているため、一緒に削除される。

## コスト

- Lambda: リクエスト数と実行時間に応じた従量課金である。呼び出さなければかからない。
- CloudWatch Logs: 取り込んだログの量と保存量に応じた従量課金である。
- IAM ロールと関数 URL そのものに料金はかからない。

数回呼び出す程度ではごくわずかだが、公開 URL を放置すると第三者に呼ばれうる。
