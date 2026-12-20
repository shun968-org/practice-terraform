# 28_api_rest_api_gateway: API Gateway で REST スタイルの API を作る

## 何の練習か

画面のボタンごとに単機能の Lambda を用意し、API Gateway で送り分ける。
`27_api_rpc_function_url` と対になる演習で、同じ 4 つの操作を別の流儀で作る。

- REST スタイルでは、パスに「対象のリソース」を書き、操作はメソッドで表す。
- 同じパスでメソッドだけが違う操作ができる(`GET` と `POST` の `/api/orders`)。
- CloudFront はパスしか見ないため、これを操作ごとの関数に送り分けられない。
- API Gateway のルートは、メソッドとパスの組み合わせで送り先を決める。
- `{id}` のようなパスの中の値を、API Gateway が取り出して関数に渡す。
- CloudFront の振り分けルールは `/api/*` の 1 つで済み、操作が増えても増えない。

2 つの演習の違いは次のとおりである。

| 観点 | 27 | 28(この演習) |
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
- DynamoDB テーブル 1 つ(オンデマンド課金、`practice-terraform-28-orders`)
- Lambda 関数 4 つ(`list`、`create`、`get`、`delete`)
  - 関数ごとに、実行ロール、ロググループを作る。関数 URL は作らない。
  - 関数ごとに、API Gateway からの呼び出しを許可する権限を 1 つ作る。
- API Gateway の HTTP API 1 つ(統合 4 つ、ルート 4 つ、`$default` ステージ)
- OAC 1 つ(S3 用)
- CloudFront ディストリビューション 1 つ(オリジン 2 つ、振り分けルール 1 つ)

操作とルートの対応は次のとおりである。

| 操作 | メソッド | パス | 許可するアクション |
| --- | --- | --- | --- |
| `list` | GET | `/api/orders` | `dynamodb:Scan` |
| `create` | POST | `/api/orders` | `dynamodb:PutItem` |
| `get` | GET | `/api/orders/{id}` | `dynamodb:GetItem` |
| `delete` | DELETE | `/api/orders/{id}` | `dynamodb:DeleteItem` |

この演習の主題は API の入口であるため、データベースは DynamoDB にしている。
DSQL は `09_dsql` で扱う。

API Gateway の URL は公開されており、CloudFront を通らずに直接呼び出せる。
HTTP API には OAC にあたる仕組みがなく、AWS WAF も直接は付けられない。
この演習では迂回を防がず、迂回できることを「確認」で確かめる。

## 構成図

![CloudFront が API Gateway に渡し、ルートが操作ごとの Lambda に送り分ける構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と provider(aws、archive)のバージョン制約を定義する。
- `providers.tf`: AWS provider のリージョンと `default_tags` を定義する。
- `locals.tf`: 操作の一覧(操作名、ルートキー、許可するアクション)を定義する。
  - ほかのファイルは、この一覧を `for_each` で回してリソースを作る。
- `variables.tf`: ログの保持日数を変数として定義する。
- `storage.tf`: 画面用の S3 バケットとバケットポリシー、DynamoDB テーブルを定義する。
- `iam.tf`: 操作ごとの実行ロールと権限ポリシーを定義する。
- `compute.tf`: 操作ごとの zip、ロググループ、Lambda 関数を定義する。
- `api.tf`: HTTP API、統合、ルート、ステージ、API Gateway からの呼び出し権限を定義する。
- `cdn.tf`: OAC、CloudFront ディストリビューション、`/api/*` の振り分けルールを定義する。
- `outputs.tf`: 画面の URL、API の URL、API Gateway の URL、関数名、
  テーブル名を出力する。
- `site/index.html`: ボタンのある画面である。ボタンごとにメソッドを変えて呼び出す。
- `src/<操作名>/handler.py`: 操作ごとの Lambda 関数の本体である。
  - `list`、`create`、`get`、`delete` の 4 つがある。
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
2. Lambda のコンソールで関数を 4 つ作成する。
   - ランタイムに Python、アーキテクチャに arm64 を選ぶ。
   - コードに `src/<操作名>/handler.py` を貼り付け、ハンドラを合わせる。
   - 環境変数 `TABLE_NAME` にテーブル名を設定する。
   - 実行ロールに、その操作に必要な DynamoDB のアクションだけを許可する。
3. API Gateway のコンソールで、HTTP API の作成を始める。
4. 統合に Lambda を選び、4 つの関数を追加する。
   - 統合は、リクエストをどの関数に渡すかの定義である。
5. ルートを 4 つ設定し、それぞれに統合を割り当てる。
   - ルートは、どのメソッドとパスをどの統合に渡すかの定義である。
   - `GET /api/orders` と `POST /api/orders` を、別の関数に割り当てる。
   - `GET /api/orders/{id}` と `DELETE /api/orders/{id}` も同じように分ける。
6. ステージは `$default` のまま、自動デプロイを有効にして作成する。
   - コンソールは、API Gateway から関数を呼び出す権限を自動で追加する。
7. S3 のコンソールで非公開のバケットを作成し、`index.html` をアップロードする。
8. CloudFront のコンソールで、S3 をオリジンにしたディストリビューションを作成する。
   - 手順は `04_static_site` と同じである。
9. ディストリビューションに、API Gateway のオリジンを追加する。
   - オリジンドメインに `<API の ID>.execute-api.ap-northeast-1.amazonaws.com` を選ぶ。
10. ビヘイビア(振り分けルール)を 1 つ追加する。
    - パスパターンに `/api/*` を入力し、手順 9 のオリジンを選ぶ。
    - 許可する HTTP メソッドに、POST などを含む選択肢を選ぶ。
    - キャッシュポリシーに `CachingDisabled` を選ぶ。
    - オリジンリクエストポリシーに `AllViewerExceptHostHeader` を選ぶ。
11. ディストリビューションのデプロイを待ち、ドメイン名をブラウザで開く。

操作を 1 つ足すときは、関数を作り、手順 4 と 5 で統合とルートを足す。
CloudFront の設定は変えなくてよい。

片付けるときは、ディストリビューションを無効化して削除し、OAC、API、関数、
ロググループ、IAM ロール、テーブル、バケットをそれぞれ削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `init`: aws と archive の 2 つの provider をダウンロードする。
- `plan`: `36 to add` になることを確認する。
  - 内訳は、操作ごとのリソースが 7 種類 × 4、共通のリソースが 8 つである。
- `apply`: ディストリビューションの作成に数分かかる。

## 確認

### 画面から呼び出す

```bash
terraform output -raw site_url
```

表示された URL をブラウザで開く。

- 「注文する」を押すと、`POST /api/orders` が送られ、一覧に 1 件増える。
- 「削除する」を押すと、`DELETE /api/orders/<ID>` が送られ、一覧から消える。
- 画面の下に、最後に送ったメソッド、パス、応答が表示される。
- ブラウザの開発者ツールで、同じパスにメソッド違いで送っていることを確認する。

### curl で呼び出す

```bash
API="$(terraform output -raw api_base_url)"
curl -s "$API"
curl -s -X POST "$API" \
  -H "Content-Type: application/json" \
  -d '{"item":"コーヒー豆"}'
```

- GET で `{"orders": [...]}` が返ることを確認する。
- POST で、登録した注文が `id` 付きで返ることを確認する。
  - パスは GET と同じで、メソッドだけが違う。別の関数が応答している。
  - `27` と違い、`x-amz-content-sha256` ヘッダーは要らない。

```bash
curl -s "$API/<上で返った id>"
curl -s -X DELETE "$API/<上で返った id>"
curl -i -X PUT "$API"
```

- GET で注文が返り、DELETE で `{"deleted": "<ID>"}` が返ることを確認する。
- PUT は 404 になり、本文が `{"message":"Not Found"}` であることを確認する。
  - 合うルートがないため、API Gateway が応答している。関数は呼ばれていない。
  - `27` では、メソッドの確認を関数の中で書いていた。

### どの関数が応答したかを確かめる

```bash
aws logs tail /aws/lambda/practice-terraform-28-create --since 10m
aws logs tail /aws/lambda/practice-terraform-28-list --since 10m
```

- POST を送った時刻のログが `create` の側にだけあることを確認する。

### CloudFront を迂回できることを確かめる

```bash
curl -s "$(terraform output -raw api_gateway_url)"
```

- CloudFront を通していないのに、一覧が返ることを確認する。
  - `27` の関数 URL は OAC で守られ、直接アクセスは 403 だった。
  - CloudFront に AWS WAF を付けても、この URL への直接アクセスには効かない。
  - 防ぐには、CloudFront に秘密のヘッダーを付けさせて API 側で検証するか、
    AWS WAF を直接付けられる REST API に変える。

### 流量の上限を確かめる

API Gateway のコンソールで、ステージ `$default` の設定を開く。

- バーストの上限が 20、レートの上限が 1 秒あたり 10 であることを確認する。
  - 超えたリクエストには、API Gateway が 429 を返す。関数は呼ばれない。

### 操作を足すときの変更量を見る

`locals.tf` の `operations` に 1 項目を足し、`src/<操作名>/handler.py` を置いて
`terraform plan` を実行する。`apply` はしなくてよい。

- 7 つのリソースが追加される。ディストリビューションには差分が出ない。
  - `27` では、ディストリビューションにオリジンと振り分けルールが増えた。

## 片付け

```bash
terraform destroy
```

ディストリビューションの無効化と削除を待つため、数分かかる。
API Gateway の URL は公開されているため、確認が終わったらすぐに実行する。

## コスト

- API Gateway(HTTP API): リクエスト数に応じた従量課金である。
- CloudFront: 転送量とリクエスト数に応じた従量課金である。
- Lambda: リクエスト数と実行時間に応じた従量課金である。
- DynamoDB: オンデマンドモードで、読み書きの回数と保存量に応じた従量課金である。
- S3 と CloudWatch Logs: 保存量と取り込み量に応じた従量課金である。

時間単位でかかる料金はない。呼び出さなければ、ほぼ料金はかからない。
`27` と比べると、API Gateway のリクエスト料金の分だけ高くなる。
