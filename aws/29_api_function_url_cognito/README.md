# 29_api_function_url_cognito: 関数 URL を WAF、OAC、Cognito で守る

## 何の練習か

`27_api_rpc_function_url` の構成に、公開する API に必要な守りを足す。
[API の守りをどこに置くか](../../docs/api-protection-patterns/README.md)の
「別系統 F」を実際に作る演習である。

- CloudFront に WAF を付け、攻撃的なリクエストと回数の多すぎる送信元を止める。
- CloudFront 用の WAF を `us-east-1` に作るため、provider に別名(alias)を付ける。
- Cognito のユーザープールでログインし、トークンを受け取る。
- 関数 URL には入口の認証がないため、関数の中でトークンを確かめる(認証)。
- 注文のキーに利用者の ID を含め、本人の注文だけを扱う(認可)。
- ログインの前に呼べる、認証なしの経路を 1 つ置く。
- OAC が `Authorization` ヘッダーを上書きするため、トークンは別のヘッダーで送る。

`27` との違いは次のとおりである。

| 観点 | 27 | 29(この演習) |
| --- | --- | --- |
| WAF | なし | CloudFront に 1 つ |
| 裏口(関数 URL の直接アクセス) | OAC で拒否 | OAC で拒否(同じ) |
| 認証 | なし | 関数が Cognito にトークンを確かめる |
| 認可 | なし。誰でもすべての注文を扱える | 本人の注文だけを扱う |
| テーブルのキー | `id` | `user_id` と `id` |
| 認証なしの経路 | すべて | `/api/health` だけ |

守りは、それぞれ別のものを止める。1 つを外すと、次のことが起きる。

| 外すもの | 起きること |
| --- | --- |
| WAF | 攻撃的なリクエストと大量の呼び出しが、関数まで届く |
| OAC | 関数 URL を直接呼ぶと、WAF を通らずに関数が動く |
| 認証 | ログインしていない人が、注文の API を呼べる |
| 認可 | ログインした人が、他人の注文を読み書きできる |

## 作るもの

- WAF の Web ACL 1 つ(`us-east-1`、ルール 2 つ)
  - 送信元 IP アドレスごとの回数制限(既定は 5 分間に 100 回)
  - AWS のマネージドルール `AWSManagedRulesCommonRuleSet`
- Cognito のユーザープール 1 つと、アプリクライアント 1 つ
- S3 バケット 1 つ(非公開)と `index.html`、バケットポリシー
- DynamoDB テーブル 1 つ(オンデマンド課金、`practice-terraform-29-orders`)
- Lambda 関数 5 つ(`health`、`list`、`create`、`get`、`cancel`)
  - 関数ごとに、実行ロール、ロググループ、関数 URL(`AWS_IAM` 認証)を作る。
  - 関数ごとに、CloudFront からの呼び出しを許可する権限を 2 つ作る。
- OAC 2 つ(S3 用と関数 URL 用)
- CloudFront ディストリビューション 1 つ(オリジン 6 つ、振り分けルール 5 つ)

操作とパスの対応は次のとおりである。

| 操作 | メソッド | パス | 認証 | 許可するアクション |
| --- | --- | --- | --- | --- |
| `health` | GET | `/api/health` | なし | なし |
| `list` | GET | `/api/orders/list` | あり | `dynamodb:Query` |
| `create` | POST | `/api/orders/create` | あり | `dynamodb:PutItem` |
| `get` | GET | `/api/orders/get?id=<ID>` | あり | `dynamodb:GetItem` |
| `cancel` | POST | `/api/orders/cancel` | あり | `dynamodb:DeleteItem` |

トークンの確かめ方は、Cognito の `GetUser` を呼ぶ方法にしている。

- 追加のライブラリが要らず、署名、期限、失効のすべてを Cognito が見る。
- 呼び出しのたびに、Cognito への通信が 1 回増える。
- 本番では、関数の中でトークンの署名を検証する方法が一般的である。
  通信が増えないが、Python では外部のライブラリが要る。

## 構成図

![WAF、OAC、Cognito で関数 URL を守る構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と provider(aws、archive)のバージョン制約を定義する。
- `providers.tf`: AWS provider を 2 つ定義する。
  - 既定のものは `ap-northeast-1`、別名 `us_east_1` のものは `us-east-1` である。
- `locals.tf`: 操作の一覧(操作名、パス、認証の要否、許可するアクション)を定義する。
- `variables.tf`: ログの保持日数と、WAF の回数制限の上限を変数として定義する。
- `waf.tf`: CloudFront に付ける Web ACL と、その 2 つのルールを定義する。
- `auth.tf`: Cognito のユーザープールとアプリクライアントを定義する。
- `storage.tf`: 画面用の S3 バケットとバケットポリシー、DynamoDB テーブルを定義する。
- `iam.tf`: 操作ごとの実行ロールと権限ポリシーを定義する。
- `compute.tf`: 操作ごとの zip、ロググループ、Lambda 関数、関数 URL、
  CloudFront からの呼び出し権限を定義する。
- `cdn.tf`: OAC、CloudFront ディストリビューション、操作ごとの振り分けルールを定義する。
  - ディストリビューションに Web ACL を付ける設定もここにある。
- `outputs.tf`: 画面と API の URL、関数 URL、ユーザープールの ID などを出力する。
- `site/index.html.tftpl`: 画面のテンプレートである。
  - アプリクライアントの ID とリージョンを、`templatefile` で埋め込む。
- `src/common/auth.py`: トークンを確かめて利用者の ID を返す、共通の処理である。
  - 認証ありの関数の zip に、`handler.py` と一緒に入れる。
- `src/<操作名>/handler.py`: 操作ごとの Lambda 関数の本体である。
  - `health`、`list`、`create`、`get`、`cancel` の 5 つがある。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `build/<操作名>.zip`: `archive_file` が作る zip である。コミットしない。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。画面の文言は変わることがある。
Terraform との違いを比べるための参考であり、演習では実行しない。

1. Cognito のコンソールでユーザープールを作成する。
   - 自己登録(セルフサインアップ)を無効にする。
2. ユーザープールにアプリクライアントを作成する。
   - クライアントシークレットを作らない設定にする。
   - 認証フローで、ユーザー名とパスワードによる認証を有効にする。
3. DynamoDB のコンソールでテーブルを作成する。
   - パーティションキーを `user_id`、ソートキーを `id` にする(どちらも文字列)。
   - キャパシティーモードをオンデマンドにする。
4. `27_api_rpc_function_url` の手順 2 から 11 と同じ手順で、次を作成する。
   - Lambda 関数 5 つと、それぞれの関数 URL(認証タイプ `AWS_IAM`)
   - S3 バケットと、CloudFront ディストリビューション
   - 関数 URL のオリジン 5 つと、ビヘイビア 5 つ
   - CloudFront からの呼び出しを許可する権限
5. 認証ありの関数には、`handler.py` と `auth.py` の 2 つのファイルを置く。
6. WAF のコンソールで、リージョンに「グローバル(CloudFront)」を選ぶ。
   - Terraform で `us-east-1` の provider を使うことに当たる。
7. Web ACL(保護パック)を作成し、保護するリソースにディストリビューションを選ぶ。
8. ルールを 2 つ追加する。
   - レートベースのルール。上限を 100、集計のキーを送信元 IP アドレスにする。
   - AWS マネージドルールの「コアルールセット」。
9. どのルールにも当てはまらないリクエストの動作を「許可」にする。
10. ディストリビューションのデプロイを待ち、ドメイン名をブラウザで開く。

片付けるときは、ディストリビューションから Web ACL を外して Web ACL を削除し、
ディストリビューションを無効化して削除する。そのあとに、OAC、関数、ロググループ、
IAM ロール、テーブル、バケット、ユーザープールをそれぞれ削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `init`: aws と archive の 2 つの provider をダウンロードする。
- `plan`: `45 to add` になることを確認する。
  - 内訳は、操作ごとのリソースが 7 種類 × 5、共通のリソースが 10 個である。
  - Web ACL だけが `us-east-1` に作られる。
- `apply`: ディストリビューションの作成に数分かかる。

## 確認

### 利用者を 2 人作る

利用者は管理者だけが作れる設定にしている。CLI で 2 人作る。
パスワードは 12 文字以上で、大文字、小文字、数字を含める。

```bash
POOL="$(terraform output -raw user_pool_id)"
for NAME in alice bob; do
  aws cognito-idp admin-create-user \
    --user-pool-id "$POOL" --username "$NAME" --message-action SUPPRESS
  aws cognito-idp admin-set-user-password \
    --user-pool-id "$POOL" --username "$NAME" \
    --password '<パスワード>' --permanent
done
```

### 認証なしの経路を呼び出す

```bash
API="$(terraform output -raw api_base_url)"
curl -i "$API/health"
```

- 200 と `{"status": "ok"}` が返ることを確認する。トークンは要らない。

### トークンなしで注文の API を呼び出す

```bash
curl -i "$API/orders/list"
```

- 401 と `{"error": "unauthorized"}` が返ることを確認する。
  - CloudFront と WAF は通っている。401 を返しているのは関数である。

### ログインして呼び出す

```bash
CLIENT="$(terraform output -raw user_pool_client_id)"
TOKEN_A="$(aws cognito-idp initiate-auth \
  --auth-flow USER_PASSWORD_AUTH --client-id "$CLIENT" \
  --auth-parameters 'USERNAME=alice,PASSWORD=<パスワード>' \
  --query AuthenticationResult.AccessToken --output text)"

BODY='{"item":"コーヒー豆"}'
HASH="$(printf '%s' "$BODY" | shasum -a 256 | cut -d ' ' -f 1)"
curl -s -X POST "$API/orders/create" \
  -H "x-access-token: $TOKEN_A" \
  -H "Content-Type: application/json" \
  -H "x-amz-content-sha256: $HASH" \
  -d "$BODY"
curl -s "$API/orders/list" -H "x-access-token: $TOKEN_A"
```

- 登録した注文が、`user_id` と `id` 付きで返ることを確認する。
- 一覧に、その注文が含まれることを確認する。

### Authorization ヘッダーでは届かないことを確かめる

```bash
curl -i "$API/orders/list" -H "Authorization: Bearer $TOKEN_A"
```

- 200 にはならないことを確認する。
  - OAC は、署名のために `Authorization` ヘッダーを上書きする。
    利用者が付けたトークンは関数に届かない。

### 他人の注文に届かないことを確かめる

```bash
TOKEN_B="$(aws cognito-idp initiate-auth \
  --auth-flow USER_PASSWORD_AUTH --client-id "$CLIENT" \
  --auth-parameters 'USERNAME=bob,PASSWORD=<パスワード>' \
  --query AuthenticationResult.AccessToken --output text)"

curl -s "$API/orders/list" -H "x-access-token: $TOKEN_B"
curl -i "$API/orders/get?id=<alice の注文の id>" -H "x-access-token: $TOKEN_B"
```

- bob の一覧が `{"orders": []}` であることを確認する。
- alice の注文の ID を指定しても、404 が返ることを確認する。
  - bob はログインしている(認証は通る)が、他人の注文は扱えない(認可)。

### 画面から呼び出す

```bash
terraform output -raw site_url
```

表示された URL をブラウザで開く。

- ログインの前に「注文する」を押すと、401 が表示される。
- 「/api/health を呼ぶ」は、ログインの前でも 200 になる。
- ユーザー名とパスワードを入力してログインすると、注文の一覧が表示される。
- 開発者ツールで、ログインの通信先が `cognito-idp` のドメインであることを見る。
  - ログインは CloudFront を通らない。CloudFront の WAF も効かない。

### 直接アクセスが拒否されることを確かめる

```bash
terraform output function_urls
curl -i "<表示された list の URL>" -H "x-access-token: $TOKEN_A"
```

- 正しいトークンを付けても、403 が返ることを確認する。
  - 関数 URL は、CloudFront の署名がないリクエストを拒否する。
    WAF を通らない呼び出しは、関数まで届かない。

### WAF の回数制限を確かめる

```bash
for i in $(seq 1 200); do
  curl -s -o /dev/null -w '%{http_code}\n' "$API/health"
done | sort | uniq -c
```

- 途中から 403 が返ることを確認する。
  - WAF は 10 秒ほどの間隔で回数を数える。上限を超えてから止まるまでに遅れがある。
    すべて 200 だった場合は、もう一度実行する。
- 止められているあいだは、同じ送信元からの画面の表示も 403 になる。
  回数が上限を下回ると、数分で元に戻る。
- WAF のコンソールでリージョンに「グローバル(CloudFront)」を選び、
  Web ACL の画面で、拒否されたリクエストの数と見本を見る。

## 片付け

```bash
terraform destroy
```

ディストリビューションの無効化と削除を待つため、数分かかる。
ユーザープールの利用者と、テーブルに残った注文も一緒に削除される。

## コスト

- WAF: Web ACL とルールに月額の固定費がかかる。時間割りで課金される。
  - Web ACL が月 5 ドル、ルールが 1 つにつき月 1 ドルで、合計は月 7 ドルほどである。
  - 検査したリクエスト数に応じた従量課金もある。
- Cognito: 月間のアクティブな利用者数に応じた課金で、無料枠がある。
- CloudFront、Lambda、DynamoDB、S3、CloudWatch Logs: 使った分だけの従量課金である。
- 関数 URL と OAC そのものに料金はかからない。

WAF は置いているだけで料金がかかる。確認が終わったら、すぐに `destroy` する。
料金は改定されるため、金額は料金表で確認する。
