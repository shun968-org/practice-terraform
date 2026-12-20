# 27_api_rpc_function_url: API Gateway なしで RPC スタイルの API を作る

## 何の練習か

画面のボタンごとに単機能の Lambda を用意し、API Gateway を置かずに呼び出す。
`28_api_rest_api_gateway` と対になる演習で、同じ 4 つの操作を別の流儀で作る。

- RPC スタイルでは、パスに「何をするか」を書く(`/api/orders/create` など)。
- CloudFront は、パスだけを見て送り先を決める。メソッドでは送り分けられない。
- 操作ごとにパスが違えば、CloudFront だけで操作ごとの関数に届けられる。
- 関数 URL を OAC で守り、CloudFront を通らない直接アクセスを拒否する。
- `for_each` と `dynamic` ブロックで、操作の一覧から関数と振り分けルールを作る。
- 操作ごとに実行ロールを分け、必要な DynamoDB のアクションだけを許可する。

2 つの演習の違いは次のとおりである。

| 観点 | 27(この演習) | 28 |
| --- | --- | --- |
| API の入口 | CloudFront → 関数 URL | CloudFront → API Gateway |
| パスが表すもの | 操作 | 対象のリソース |
| 送り分けるもの | CloudFront(パス) | API Gateway(メソッドとパス) |
| 操作を足すときに増えるもの | 関数 URL、オリジン、ルール | ルートと統合 |
| 直接アクセスの拒否 | OAC でできる | 標準の仕組みがない |
| メソッドの確認 | 関数の中で行う | API Gateway が行う |
| 本文のハッシュ | 画面側で付ける | 不要 |

## 作るもの

- S3 バケット 1 つ(非公開)と `index.html`、バケットポリシー
- DynamoDB テーブル 1 つ(オンデマンド課金、`practice-terraform-27-orders`)
- Lambda 関数 4 つ(`list`、`create`、`get`、`cancel`)
  - 関数ごとに、実行ロール、ロググループ、関数 URL(`AWS_IAM` 認証)を作る。
  - 関数ごとに、CloudFront からの呼び出しを許可する権限を 2 つ作る。
- OAC 2 つ(S3 用と関数 URL 用)
- CloudFront ディストリビューション 1 つ(オリジン 5 つ、振り分けルール 4 つ)

操作とパスの対応は次のとおりである。

| 操作 | メソッド | パス | 許可するアクション |
| --- | --- | --- | --- |
| `list` | GET | `/api/orders/list` | `dynamodb:Scan` |
| `create` | POST | `/api/orders/create` | `dynamodb:PutItem` |
| `get` | GET | `/api/orders/get?id=<ID>` | `dynamodb:GetItem` |
| `cancel` | POST | `/api/orders/cancel` | `dynamodb:DeleteItem` |

この演習の主題は API の入口であるため、データベースは DynamoDB にしている。
DSQL は `09_dsql` で扱う。

## 構成図

![CloudFront がパスを見て、操作ごとの Lambda の関数 URL に送り分ける構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と provider(aws、archive)のバージョン制約を定義する。
- `providers.tf`: AWS provider のリージョンと `default_tags` を定義する。
- `locals.tf`: 操作の一覧(操作名、パス、許可するアクション)を定義する。
  - ほかのファイルは、この一覧を `for_each` で回してリソースを作る。
- `variables.tf`: ログの保持日数を変数として定義する。
- `storage.tf`: 画面用の S3 バケットとバケットポリシー、DynamoDB テーブルを定義する。
- `iam.tf`: 操作ごとの実行ロールと権限ポリシーを定義する。
- `compute.tf`: 操作ごとの zip、ロググループ、Lambda 関数、関数 URL、
  CloudFront からの呼び出し権限を定義する。
- `cdn.tf`: OAC、CloudFront ディストリビューション、操作ごとの振り分けルールを定義する。
- `outputs.tf`: 画面の URL、API の URL、関数名、関数 URL、テーブル名を出力する。
- `site/index.html`: ボタンのある画面である。ボタンごとに別のパスを呼び出す。
- `src/<操作名>/handler.py`: 操作ごとの Lambda 関数の本体である。
  - `list`、`create`、`get`、`cancel` の 4 つがある。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `build/<操作名>.zip`: `archive_file` が作る zip である。コミットしない。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。画面の文言は変わることがある。
Terraform との違いを比べるための参考であり、演習では実行しない。

1. DynamoDB のコンソールでテーブルを作成する。
   - パーティションキーを `id`(文字列)にし、キャパシティーモードをオンデマンドにする。
2. Lambda のコンソールで関数を 1 つ作成する。
   - ランタイムに Python、アーキテクチャに arm64 を選ぶ。
   - コードに `src/list/handler.py` を貼り付け、ハンドラを合わせる。
   - 環境変数 `TABLE_NAME` にテーブル名を設定する。
3. 関数の実行ロールに、その操作に必要な DynamoDB のアクションだけを許可する。
4. 関数の設定で関数 URL を作成し、認証タイプに `AWS_IAM` を選ぶ。
5. 手順 2 から 4 を、`create`、`get`、`cancel` についても繰り返す。
6. S3 のコンソールで非公開のバケットを作成し、`index.html` をアップロードする。
7. CloudFront のコンソールで、S3 をオリジンにしたディストリビューションを作成する。
   - 手順は `04_static_site` と同じである。
8. ディストリビューションに、関数 URL のオリジンを 1 つ追加する。
   - オリジンドメインに関数 URL のドメイン名を入力する。
   - オリジンアクセスで、種類が Lambda の OAC を作成して選ぶ。
9. ビヘイビア(振り分けルール)を 1 つ追加する。
   - パスパターンに `/api/orders/list` を入力し、手順 8 のオリジンを選ぶ。
   - 許可する HTTP メソッドに、POST などを含む選択肢を選ぶ。
   - キャッシュポリシーに `CachingDisabled` を選ぶ。
   - オリジンリクエストポリシーに `AllViewerExceptHostHeader` を選ぶ。
10. 手順 8 と 9 を、残りの 3 つの関数についても繰り返す。
11. 各関数に、CloudFront からの呼び出しを許可する権限を追加する。
    - CloudFront のコンソールが表示する CLI コマンドを、関数ごとに実行する。
12. ディストリビューションのデプロイを待ち、ドメイン名をブラウザで開く。

操作を 1 つ足すたびに、手順 2 から 4 と、手順 8、9、11 を繰り返すことになる。
Terraform では、`locals.tf` の一覧に 1 項目を足し、`handler.py` を置くだけである。

片付けるときは、ディストリビューションを無効化して削除し、OAC、関数、
ロググループ、IAM ロール、テーブル、バケットをそれぞれ削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `init`: aws と archive の 2 つの provider をダウンロードする。
- `plan`: `35 to add` になることを確認する。
  - 内訳は、操作ごとのリソースが 7 種類 × 4、共通のリソースが 7 つである。
- `apply`: ディストリビューションの作成に数分かかる。

## 確認

### 画面から呼び出す

```bash
terraform output -raw site_url
```

表示された URL をブラウザで開く。

- 「注文する」を押すと、`POST /api/orders/create` が送られ、一覧に 1 件増える。
- 「取り消す」を押すと、`POST /api/orders/cancel` が送られ、一覧から消える。
- 画面の下に、最後に送ったメソッド、パス、応答が表示される。
- ブラウザの開発者ツールで、ボタンごとにパスが違うことを確認する。

### curl で呼び出す

```bash
API="$(terraform output -raw api_base_url)"
curl -s "$API/list"
```

- `{"orders": [...]}` が返ることを確認する。

本文のある POST には、本文の SHA-256 を `x-amz-content-sha256` ヘッダーに付ける。

```bash
BODY='{"item":"コーヒー豆"}'
HASH="$(printf '%s' "$BODY" | shasum -a 256 | cut -d ' ' -f 1)"
curl -s -X POST "$API/create" \
  -H "Content-Type: application/json" \
  -H "x-amz-content-sha256: $HASH" \
  -d "$BODY"
```

- 登録した注文が `id` 付きで返ることを確認する。
- `-H "x-amz-content-sha256: $HASH"` の行を消して実行し、403 になることを確認する。
  - CloudFront は本文を読まずに署名するため、ハッシュ値を呼び出す側から受け取る。
    ハッシュ値がないと、関数 URL での署名の検証に失敗する。

```bash
curl -s "$API/get?id=<上で返った id>"
curl -i -X DELETE "$API/list"
```

- `get` で、登録した注文が返ることを確認する。
- `list` に DELETE を送ると、405 が返ることを確認する。
  - CloudFront はメソッドを見ずに `list` の関数へ届ける。
    405 を返しているのは `handler.py` の中の確認である。

### 直接アクセスが拒否されることを確かめる

```bash
terraform output function_urls
curl -i "<表示された list の URL>"
```

- 403 が返り、本文が `{"Message":"Forbidden"}` であることを確認する。
  - 関数 URL は `AWS_IAM` 認証で、CloudFront の署名がないリクエストを拒否する。
  - `06_lambda` の関数 URL(認証なし)との違いである。

### 権限が操作ごとに分かれていることを確かめる

```bash
aws iam list-roles \
  --query "Roles[?starts_with(RoleName, 'practice-terraform-27-')].RoleName"
```

- ロールが 4 つあることを確認する。
- IAM のコンソールで各ロールのポリシーを開き、アクションが 1 つずつであることを見る。

### 操作を足すときの変更量を見る

`locals.tf` の `operations` に 1 項目を足し、`src/<操作名>/handler.py` を置いて
`terraform plan` を実行する。`apply` はしなくてよい。

- 7 つのリソースが追加され、ディストリビューションが `update in-place` になる。
- ディストリビューションの差分に、オリジンと振り分けルールが 1 つずつ増えている。

## 片付け

```bash
terraform destroy
```

ディストリビューションの無効化と削除を待つため、数分かかる。
テーブルに残った注文も、テーブルごと削除される。

## コスト

- CloudFront: 転送量とリクエスト数に応じた従量課金である。
- Lambda: リクエスト数と実行時間に応じた従量課金である。
- DynamoDB: オンデマンドモードで、読み書きの回数と保存量に応じた従量課金である。
- S3 と CloudWatch Logs: 保存量と取り込み量に応じた従量課金である。
- 関数 URL と OAC そのものに料金はかからない。

時間単位でかかる料金はない。呼び出さなければ、ほぼ料金はかからない。
