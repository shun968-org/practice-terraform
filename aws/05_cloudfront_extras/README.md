# 05_cloudfront_extras: CloudFront の設定を拡張する

## 何の練習か

`04_static_site` と同じ構成のサイトに、CloudFront の機能を 3 つ足す。
このディレクトリは `04_static_site` を参照せず、単独で動く。

- キャッシュポリシーを自分で作り、TTL とキャッシュキーを決める。
- カスタムエラーレスポンスで、自前の 404 ページを返す。
- CloudFront Functions で、ディレクトリの URL に `index.html` を補う。
- `for_each` で、複数のファイルを 1 つの resource ブロックからアップロードする。
- `templatefile` で、テンプレートに変数を埋め込んで文字列を作る。

## 作るもの

- S3 バケット 1 つ(非公開、`force_destroy` 有効)
- S3 オブジェクト 4 つ(`site/` 以下のファイルの数だけ作られる)
- バケットポリシー 1 つ
- CloudFront の OAC 1 つ
- CloudFront のキャッシュポリシー 1 つ
  - 既定の TTL は `default_ttl_seconds`(既定値 60 秒)で変えられる。
  - Cookie、ヘッダー、クエリ文字列はキャッシュキーに含めない。
- CloudFront Function 1 つ(viewer-request で実行する)
  - `/about/` と `/about` を `/about/index.html` に書き換える。
- CloudFront ディストリビューション 1 つ
  - S3 が返す `403` を `/404.html` に差し替え、`404` として返す。

非公開のバケットは、存在しないキーへのリクエストに `404` ではなく `403` を返す。
バケットポリシーで `s3:ListBucket` を許可していないためである。
そのため、カスタムエラーレスポンスは `403` を対象にしている。

## 構成図

![CloudFront Function、キャッシュポリシー、カスタムエラーレスポンスを足した構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョンと `default_tags`)を定義する。
- `variables.tf`: 既定の TTL と、補うファイル名の変数を定義する。
- `locals.tf`: アップロードするファイルの一覧と、
  拡張子から Content-Type を引く表を定義する。
- `storage.tf`: バケット、オブジェクト(`for_each`)、バケットポリシーを定義する。
- `cdn.tf`: OAC、キャッシュポリシー、CloudFront Function、
  ディストリビューションを定義する。
- `outputs.tf`: バケット名、ディストリビューション ID、確認用の URL、
  アップロードしたファイルの一覧を出力する。
- `functions/rewrite.js.tftpl`: CloudFront Function のコードのテンプレートである。
  - `${index_document}` の部分が `templatefile` で置き換えられる。
- `site/index.html`: サイトのトップページである。
- `site/about/index.html`: URL の書き換えを確認するためのページである。
- `site/404.html`: カスタムエラーレスポンスで返すページである。
- `site/css/style.css`: Content-Type の出し分けを確認するためのスタイルシートである。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。画面の文言は変わることがある。

1. `04_static_site` の手順で、バケットとディストリビューションを作る。
   - `site/` 以下の 4 ファイルを、フォルダ構成を保ってアップロードする。
2. CloudFront のコンソールの「ポリシー」でキャッシュポリシーを作成する。
   - 最小 TTL を 0、デフォルト TTL を 60、最大 TTL を 86400 にする。
   - ヘッダー、Cookie、クエリ文字列はすべて「なし」にする。
   - 圧縮は Gzip と Brotli を有効にする。
3. CloudFront のコンソールの「関数」で関数を作成する。
   - ランタイムは `cloudfront-js-2.0` を選ぶ。
   - コードには、テンプレートの `${index_document}` を `index.html` に
     置き換えたものを貼り付ける。
   - 保存したあと「発行」する。発行しないとディストリビューションに関連付けられない。
4. ディストリビューションの「ビヘイビア」タブでデフォルトのビヘイビアを編集する。
   - キャッシュポリシーを手順 2 のものに変える。
   - 関数の関連付けの「ビューワーリクエスト」に手順 3 の関数を選ぶ。
5. ディストリビューションの「エラーページ」タブでカスタムエラーレスポンスを作成する。
   - HTTP エラーコードに `403` を選ぶ。
   - レスポンスページのパスに `/404.html` を入力する。
   - HTTP レスポンスコードに `404` を選ぶ。
6. ディストリビューションのデプロイが終わるのを待つ。

片付けるときは、ディストリビューションを無効化し、反映を待ってから削除する。
続けて関数、キャッシュポリシー、OAC、バケットを削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `plan`: `10 to add` になることを確認する。
  - `aws_s3_object.site["about/index.html"]` のように、
    `for_each` のキーがアドレスに入ることを確認する。
- `apply`: ディストリビューションの作成に数分かかる。

変数を変えるときは `-var` で渡す。

```bash
terraform apply -var 'default_ttl_seconds=10'
```

## 確認

まず、アップロードしたファイルと Content-Type を確認する。

```bash
terraform output uploaded_files
terraform state list
```

次に、CloudFront 経由の応答を確認する。

```bash
SITE_URL="$(terraform output -raw site_url)"
curl -i "${SITE_URL}"
curl -i "${SITE_URL}about/"
curl -i "${SITE_URL}about"
curl -i "${SITE_URL}css/style.css"
curl -i "${SITE_URL}no-such-page"
```

- `/`、`/about/`、`/about` は `200` と HTML が返ることを確認する。
  - 後ろの 2 つは CloudFront Function が URL を書き換えた結果である。
- `/css/style.css` の `content-type` が `text/css` であることを確認する。
- `/no-such-page` は `404` と `404.html` の内容が返ることを確認する。
- 同じ URL に 2 回アクセスし、`x-cache` ヘッダーが
  `Miss from cloudfront` から `Hit from cloudfront` に変わることを確認する。
  - `default_ttl_seconds` の秒数が過ぎると、再びオリジンに問い合わせる。

S3 への直接アクセスが拒否されることも確認する。

```bash
curl -i "$(terraform output -raw s3_object_url)"
```

- `403`(`AccessDenied`)が返ることを確認する。

最後に、`for_each` の動きを確かめる。

1. `site/` に新しいファイル(例: `site/robots.txt`)を追加する。
2. `terraform plan` を実行し、追加したファイルの分だけ `1 to add` になることを確認する。
3. 既存のファイルの内容を書き換える。
4. `terraform plan` を実行し、そのファイルだけが変更対象になることを確認する。

## 片付け

```bash
terraform destroy
```

- バケットは `force_destroy = true` のため、オブジェクトごと削除される。
- ディストリビューションは無効化してから削除されるため、数分かかる。
- 関数とキャッシュポリシーは、ディストリビューションの削除後に削除される。

## コスト

時間課金のリソースはない。

- CloudFront: リクエスト数とデータ転送量に応じて課金される。
- CloudFront Functions: 関数の実行回数に応じて課金される。
- S3: 保存容量とリクエスト数に応じて課金される。
- キャッシュポリシーと OAC: 作成しただけでは課金されない。

数回アクセスして確認する程度であれば、利用量はごく小さい。
最新の料金と無料枠は公式の料金ページで確認する。

## 任意課題: 独自ドメインを設定する

この節は任意であり、このディレクトリのコードには含めていない。
ドメインの登録料と更新料がかかるため、必要な場合だけ取り組む。
Route 53 のホストゾーンにも月額の料金がかかる。

### 前提

- ドメインを所有し、Route 53 にそのドメインのパブリックホストゾーンがある。
- CloudFront で使う ACM 証明書は、`us-east-1` リージョンに作る必要がある。
  - 東京リージョンに作った証明書は CloudFront に設定できない。
  - そのため、`us-east-1` 向けの provider を `alias` 付きで追加する。
  - provider の `alias` は `17_multi_region_data` で詳しく扱う。

### 追加するもの

1. `us-east-1` 向けの provider(`alias = "us_east_1"`)
2. ACM 証明書(`aws_acm_certificate`、検証方法は DNS)
3. 検証用の DNS レコード(`aws_route53_record`)
4. 検証の完了待ち(`aws_acm_certificate_validation`)
5. ディストリビューションの `aliases` と `viewer_certificate` の変更
6. ドメインを CloudFront に向けるエイリアスレコード(`aws_route53_record`)

### コードの例

次のコードは追加する内容の概略である。
このリポジトリでは `validate` も `apply` もしていないため、
使うときは provider のドキュメントで引数を確認する。

```hcl
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

data "aws_route53_zone" "this" {
  name = var.zone_name
}

resource "aws_acm_certificate" "site" {
  provider = aws.us_east_1

  domain_name       = var.domain_name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "validation" {
  for_each = {
    for option in aws_acm_certificate.site.domain_validation_options :
    option.domain_name => option
  }

  zone_id = data.aws_route53_zone.this.zone_id
  name    = each.value.resource_record_name
  type    = each.value.resource_record_type
  records = [each.value.resource_record_value]
  ttl     = 60
}

resource "aws_acm_certificate_validation" "site" {
  provider = aws.us_east_1

  certificate_arn = aws_acm_certificate.site.arn
  validation_record_fqdns = [
    for record in aws_route53_record.validation : record.fqdn
  ]
}

resource "aws_route53_record" "site" {
  zone_id = data.aws_route53_zone.this.zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name    = aws_cloudfront_distribution.site.domain_name
    zone_id = aws_cloudfront_distribution.site.hosted_zone_id

    evaluate_target_health = false
  }
}
```

ディストリビューションには `aliases` を足し、`viewer_certificate` を差し替える。

```hcl
resource "aws_cloudfront_distribution" "site" {
  # ほかの引数は変えない。
  aliases = [var.domain_name]

  viewer_certificate {
    acm_certificate_arn = (
      aws_acm_certificate_validation.site.certificate_arn
    )
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }
}
```

- `domain_name` と `zone_name` は、既定値のない variable として追加する。
  - 値は `terraform.tfvars` に書く。`*.tfvars` はコミットされない。
- IPv6 でも名前解決させる場合は、`type = "AAAA"` のレコードも同じ内容で作る。
- 片付けは `terraform destroy` でできる。
  - ホストゾーンとドメインそのものは Terraform の管理外のため残る。
