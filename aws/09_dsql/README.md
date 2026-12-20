# 09_dsql: Aurora DSQL クラスターに Lambda から IAM 認証で接続する

## 何の練習か

サーバーレスの分散 SQL データベースである Aurora DSQL を作り、
パスワードではなく IAM 認証トークンで接続する。

- `aws_dsql_cluster` リソースの使い方を知る。
- IAM ポリシー(`dsql:DbConnectAdmin`)で接続を許可する仕組みを知る。
- Lambda の実行ロールの認証情報からトークンを作り、接続する流れを知る。
- ランタイムにないライブラリを Lambda レイヤーで追加する方法を知る。

## 作るもの

- Aurora DSQL クラスター 1 つ(シングルリージョン、削除保護なし)
- Lambda 関数 1 つ(Python 3.13、VPC の外に置く)
- Lambda レイヤー 1 つ(PostgreSQL ドライバー `pg8000` を入れる)
- Lambda の実行ロールとインラインポリシー
- CloudWatch Logs のロググループ(保持 7 日)

DSQL は VPC もインスタンスサイズも指定しない。
クラスターを作ると、次の形式のエンドポイントが決まる。

```text
<クラスター ID>.dsql.<リージョン>.on.aws
```

Lambda は実行のたびに次の処理をする。

1. boto3 の `dsql` クライアントで admin ロール用のトークンを作る。
2. ユーザー `admin`、データベース `postgres`、パスワードにトークンを
   指定して TLS で接続する。
3. `visits` テーブルがなければ作り、1 行追加して、件数を返す。

トークンは接続の確立にだけ使われ、既定では 15 分で失効する。
関数 URL は作らない。認証なしで誰でも DB に書き込めてしまうためである。
動作確認は `aws lambda invoke` で行う。

## 構成図

![Lambda が IAM 認証トークンで Aurora DSQL に接続する構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と provider(aws、archive)の
  バージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
- `main.tf`: DSQL クラスターを定義する。
- `iam.tf`: Lambda の実行ロールと、DSQL への接続とログ出力を許可する
  ポリシーを定義する。
- `lambda.tf`: 関数とレイヤーの zip、レイヤー、ロググループ、
  Lambda 関数を定義する。
- `locals.tf`: クラスター ID から組み立てたエンドポイントと関数名を定義する。
- `variables.tf`: リージョンと名前の prefix を変数として定義する。
- `outputs.tf`: クラスターの ARN、ID、エンドポイントと関数名を出力する。
- `src/handler.py`: Lambda 関数のコードである。
  トークンを作って DSQL に接続し、SQL を実行する。
- `requirements.txt`: レイヤーに入れるライブラリ(`pg8000`)を指定する。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを
  記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `build/`: zip とレイヤーの中身を置く作業用ディレクトリである。
  - `.gitignore` で除外しており、リポジトリには含まれない。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。

1. AWS マネジメントコンソールにサインインし、リージョンを「東京」にする。
2. サービス検索で「Aurora DSQL」を開き、クラスターの作成を選ぶ。
3. クラスターの構成でシングルリージョンを選ぶ。
4. 削除保護は既定で有効になっているため、無効にしてから作成する。
5. クラスターの詳細画面で、状態がアクティブになるまで待つ。
   クラスター ID とエンドポイントを控える。
6. 「IAM」を開き、信頼するサービスを Lambda にしたロールを作る。
7. 作ったロールにインラインポリシーを追加する。
   - アクション `dsql:DbConnectAdmin` を、手順 5 のクラスターの ARN に
     対して許可する。
   - ログ出力用に `logs:CreateLogStream` と `logs:PutLogEvents` を許可する。
8. 手元で「Terraform での実行手順」のビルドを行い、
   `build/layer/` の中身(`python/` ディレクトリ)を zip にまとめる。
9. 「Lambda」を開き、レイヤーの作成で手順 8 の zip をアップロードする。
   互換ランタイムに Python 3.13 を選ぶ。
10. 関数の作成で、ランタイムに Python 3.13、実行ロールに手順 6 のロールを
    選ぶ。
11. コードエディタに `src/handler.py` の内容を貼り付け、
    ハンドラーを `handler.handler` にしてデプロイする。
    - エディタ上のファイル名を `handler.py` にする必要がある。
12. 関数に手順 9 のレイヤーを追加する。
13. 設定で、環境変数 `DSQL_ENDPOINT` にエンドポイントを設定し、
    タイムアウトを 15 秒にする。
14. テストタブから空のイベント(`{}`)で実行し、件数が返ることを確認する。

片付けるときは、Lambda 関数、レイヤー、ロググループ、IAM ロール、
DSQL クラスターの順に削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

最初に、レイヤーに入れるドライバーを `build/layer/python/` に用意する。
Lambda のランタイムには PostgreSQL ドライバーが含まれないためである。

```bash
python3 -m pip install --no-compile \
  --target build/layer/python -r requirements.txt
```

- `pg8000` は純粋な Python 製であり、OS や CPU を問わず同じ手順で使える。
- `--no-compile` は `.pyc` を作らず、zip の中身を毎回同じにするために付ける。
- レイヤーは zip 直下の `python/` を読み込むため、この位置に入れる。
- `build/` は `.gitignore` で除外しており、第三者のコードはコミットしない。

続けて Terraform を実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `validate` はビルド前でも通る。
- `plan` と `apply` は `build/layer/` がないと `archive_file` の読み取りで失敗する。
  その場合は上のビルドをやり直す。

## 確認

Lambda を呼び出し、DSQL に接続できることを確認する。

```bash
aws lambda invoke --region ap-northeast-1 \
  --function-name "$(terraform output -raw function_name)" \
  /dev/stdout
```

- `visit_count` が返り、呼び出すたびに 1 ずつ増えることを確認する。
- 失敗したときは、ロググループ `/aws/lambda/<関数名>` のログを見る。

手元から直接つなぐ場合は、自分の認証情報でトークンを作る。
自分の IAM ユーザーやロールにも `dsql:DbConnectAdmin` が必要である。

```bash
aws dsql generate-db-connect-admin-auth-token \
  --region ap-northeast-1 \
  --hostname "$(terraform output -raw dsql_endpoint)"
```

- コンソールでは、クラスターの詳細画面からクエリエディタに admin で接続し、
  `SELECT * FROM visits;` を実行して行が入っていることを確認する。
- IAM ポリシーから `dsql:DbConnectAdmin` を外して `apply` すると、
  接続が拒否されることを確認できる。
  - IAM の変更は、反映まで少し時間がかかることがある。

## 片付け

```bash
terraform destroy
```

削除保護を無効にしているため、クラスターはデータごと削除される。
`build/` は手元に残るため、不要なら `rm -rf build` で消す。

## コスト

- DSQL はクラスターを置いているだけの時間課金がなく、
  処理量とストレージ量に応じた従量課金である。
  - この演習の数回の SQL と数行のデータでは、ごく小さい。
- Lambda は呼び出し回数と実行時間、CloudWatch Logs はログ量に応じた
  従量課金である。
- 具体的な単価と無料利用枠は、着手時に公式の料金ページで確認する。
