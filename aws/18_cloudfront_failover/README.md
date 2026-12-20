# 18_cloudfront_failover: CloudFront のオリジングループで切り替える

## 何の練習か

CloudFront のオリジンを 2 つのリージョンに置き、片方が落ちたら
もう片方に自動で切り替える構成を作る。

- オリジングループ(プライマリとセカンダリ)を設定する。
- フェイルオーバーの条件になるステータスコードを理解する。
- provider の `alias` で 2 つのリージョンにバケットを作る。
- 障害を再現し、切り替わりと復旧を観察する。
- キャッシュがフェイルオーバーの見え方に与える影響を知る。

## 作るもの

- プライマリオリジン: 非公開の S3 バケット(東京 `ap-northeast-1`)
- セカンダリオリジン: 非公開の S3 バケット(大阪 `ap-northeast-3`)
- それぞれのバケットの `index.html`
  - 同じテンプレートから作り、`origin: primary (ap-northeast-1)` のように
    役割とリージョン名の 1 行だけが異なる。
- それぞれのバケットポリシー(CloudFront からの `s3:GetObject` だけを許可)
- OAC(Origin Access Control)1 つ(2 つのオリジンで共用)
- CloudFront distribution 1 つ
  - オリジン 2 つと、それをまとめるオリジングループ 1 つ
  - デフォルトのキャッシュビヘイビアの転送先はオリジングループ

### フェイルオーバーの仕組み

CloudFront はリクエストごとに次のように動く。

1. キャッシュにあれば、オリジンに問い合わせずに返す。
2. キャッシュになければ、必ずプライマリに問い合わせる。
3. プライマリが条件のステータスコードを返したら、同じリクエストを
   セカンダリに送り直す。
4. 次のリクエストでも、またプライマリから試す。
   「セカンダリに切り替わったまま」にはならない。

条件に指定できるステータスコードは次のとおりである。

- 400、403、404、416、429、500、502、503、504

この演習では `403, 404, 500, 502, 503, 504` を指定する。

- 503 を含めると、プライマリに接続できない場合も切り替わる。
- 504 を含めると、プライマリの応答がタイムアウトした場合も切り替わる。
- 切り替わるのは `GET`、`HEAD`、`OPTIONS` のリクエストだけである。

### S3 オリジンが返すステータスコード

OAC のバケットポリシーは `s3:GetObject` だけを許可し、
`s3:ListBucket` は許可しない。このとき S3 は次のように応答する。

- オブジェクトがある: 200
- オブジェクトがない: 404 ではなく 403
  - 一覧の権限がない相手に、存在するかどうかを教えないためである。
- バケットポリシーで許可されていない: 403

つまり S3 オリジンの異常の多くは 403 として現れる。
フェイルオーバーの条件に 403 を入れているのはこのためである。

## 構成図

![CloudFront のオリジングループで東京と大阪の S3 を切り替える構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: 東京用(デフォルト)と大阪用(`alias = "secondary"`)の
  2 つの AWS provider を定義する。
- `locals.tf`: `default_tags` の値と、オリジン、オリジングループの ID を
  定義する。
- `variables.tf`: リージョン、フェイルオーバーの条件、キャッシュポリシー名、
  障害を再現するスイッチの variable を定義する。
- `storage.tf`: 2 つのバケット、`index.html`、バケットポリシーを定義する。
- `cloudfront.tf`: OAC と、オリジングループを持つ distribution を定義する。
- `outputs.tf`: サイトの URL、distribution の ID、バケット名を出力する。
- `site/index.html.tftpl`: `index.html` のテンプレートである。
  `templatefile` で役割とリージョン名を埋め込む。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを
  記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。

1. S3 で、東京と大阪にバケットを 1 つずつ作る。
   パブリックアクセスのブロックは既定(すべてブロック)のままにする。
2. それぞれのバケットに `index.html` をアップロードする。
   どちらのバケットか分かるよう、本文を 1 行変えておく。
3. CloudFront を開き、distribution を作る。
   オリジンに東京のバケットを選び、オリジンアクセスには OAC を選ぶ。
   デフォルトルートオブジェクトは `index.html` にする。
4. 作成後、distribution の「オリジン」タブでオリジンを追加する。
   大阪のバケットを選び、同じ OAC を指定する。
5. 東京と大阪のバケットの「アクセス許可」タブで、バケットポリシーを設定する。
   CloudFront のサービスプリンシパルに `s3:GetObject` を許可し、
   条件 `AWS:SourceArn` にこの distribution の ARN を指定する。
   コンソールが表示するポリシーをコピーして使える。
6. 「オリジン」タブのオリジングループで、オリジングループを作成する。
   2 つのオリジンを追加し、東京をプライマリ(優先順位が上)にする。
7. フェイルオーバーの条件にするステータスコードを選ぶ。
8. 「ビヘイビア」タブでデフォルトのビヘイビアを編集し、
   オリジンをオリジングループに変更する。
   キャッシュポリシーは `CachingDisabled` を選ぶ。
9. デプロイが終わるまで待つ。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- distribution の作成には数分かかる。
- バケットポリシーは distribution の ARN を参照するため、
  distribution の後に作られる。

## 確認

ブラウザはページをキャッシュすることがあるため、`curl` で確認する。

### 1. 通常時はプライマリが返る

```bash
URL=$(terraform output -raw site_url)
curl -s "${URL}" | grep origin
```

`origin: primary (ap-northeast-1)` と表示される。

### 2. プライマリの障害を再現する

リージョン全体の障害は起こせないため、プライマリのバケットポリシーを外して
CloudFront が読めない状態にする。S3 は 403 を返し、条件に一致する。

```bash
terraform apply -var simulate_primary_failure=true
```

`plan` の差分は、プライマリのバケットポリシーの削除 1 件だけになる。

```bash
curl -s "${URL}" | grep origin
```

`origin: secondary (ap-northeast-3)` に変わる。

- ポリシーの変更が効くまで少し時間がかかることがある。
  変わらなければ数十秒おいて再実行する。
- 利用者から見たステータスコードは 200 のままである。確認する。

  ```bash
  curl -s -o /dev/null -w '%{http_code}\n' "${URL}"
  ```

別の再現方法として、プライマリの `index.html` を消してもよい。
前述のとおり、オブジェクトがない場合も S3 は 403 を返す。

```bash
aws s3 rm "s3://$(terraform output -raw primary_bucket_name)/index.html"
```

### 3. 復旧する

```bash
terraform apply
curl -s "${URL}" | grep origin
```

- variable を指定しなければ既定の `false` に戻り、バケットポリシーが
  作り直される。
- `index.html` を消した場合も、`apply` がオブジェクトの欠落を検出して
  作り直す。
- 表示が `origin: primary (ap-northeast-1)` に戻る。
  CloudFront は毎回プライマリから試すため、切り戻しの操作は要らない。

### 4. 両方にないパスを試す

```bash
curl -s -o /dev/null -w '%{http_code}\n' "${URL}nothing.html"
```

プライマリが 403 を返してセカンダリに切り替わるが、セカンダリも 403 を返す。
利用者には 403 が返る。フェイルオーバーは「存在しないページ」を
救うものではない。

### 5. キャッシュの影響を見る(任意)

ここまでは `Managed-CachingDisabled` を使い、毎回オリジンに問い合わせていた。
実運用に近い `Managed-CachingOptimized` に変えて、同じ操作を繰り返す。

```bash
terraform apply -var cache_policy_name=Managed-CachingOptimized
curl -s -D - "${URL}" | grep -i -e x-cache -e origin

terraform apply \
  -var cache_policy_name=Managed-CachingOptimized \
  -var simulate_primary_failure=true
curl -s -D - "${URL}" | grep -i -e x-cache -e origin
```

- 障害を再現したあとも、`x-cache: Hit from cloudfront` とともに
  プライマリのページが返り続けることがある。
  キャッシュにある間は、オリジンに問い合わせないためである。
- 逆に、障害中にセカンダリのページがキャッシュされると、
  復旧後もしばらくセカンダリのページが返る。
- キャッシュはエッジロケーションごとに持つため、結果が揺れることもある。
- すぐに切り替えたい場合は、キャッシュを無効化(invalidation)する。

  ```bash
  aws cloudfront create-invalidation \
    --distribution-id "$(terraform output -raw distribution_id)" \
    --paths '/*'
  ```

キャッシュは障害を隠してくれる一方、切り替わりの確認を難しくする。

## 任意課題: Route 53 のフェイルオーバールーティング

この演習では実装しない。独自ドメイン(Route 53 のホストゾーン)が必要である。

オリジングループは CloudFront がリクエスト単位で切り替える。
Route 53 のフェイルオーバールーティングは、DNS の応答を切り替える。

- 同じ名前のレコードを 2 つ作り、片方を PRIMARY、もう片方を SECONDARY に
  する(`aws_route53_record` の `failover_routing_policy`)。
- プライマリ側にヘルスチェック(`aws_route53_health_check`)を関連付ける。
- ヘルスチェックが失敗すると、Route 53 はセカンダリのレコードを返す。
- 切り替わりは DNS の TTL の分だけ遅れる。

CloudFront を経由しないエンドポイント、たとえばリージョンごとの ALB を
切り替える場合に使う。`05_cloudfront_extras` の任意課題で独自ドメインを
用意していれば、同じホストゾーンで試せる。

## 片付け

```bash
terraform destroy
```

- `simulate_primary_failure=true` や `cache_policy_name` を付けて `apply`
  した状態でも、追加の指定なしで `destroy` できる。
- バケットは `force_destroy = true` のため、オブジェクトごと削除される。
- distribution の削除には、無効化とデプロイ待ちのため数分かかる。

## コスト

- CloudFront: リクエスト数とデータ転送量に応じて課金される。
  時間課金はない。数回の `curl` であればごくわずかである。
- S3: 保存しているデータ量とリクエスト数に応じて課金される。
  小さな HTML が 2 つだけである。
- OAC とバケットポリシー: 無料である。
- 任意課題の Route 53 は、ホストゾーンとヘルスチェックに月額がかかり、
  ドメイン代も別にかかる。
