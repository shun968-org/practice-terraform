# cdn

CloudFront ディストリビューションを作る。
既定では S3 バケットへ、`/api/*` は ALB へリクエストを振り分ける。

- S3 には OAC で署名してアクセスする。
- ALB には HTTP で接続し、応答をキャッシュしない。
- 独自ドメインは扱わず、既定の `*.cloudfront.net` を使う。

S3 のバケットポリシーは作らない。
出力の `distribution_arn` を使って、呼び出し側が設定する。

## 入力

- `alb_dns_name`: API のオリジンにする ALB の DNS 名(必須)
- `name`: コメントと OAC の名前に使う文字列(必須)
- `s3_bucket_regional_domain_name`: S3 バケットのリージョン別ドメイン名(必須)
- `api_path_pattern`: ALB に流すパスのパターン(既定 `/api/*`)
- `price_class`: エッジロケーションの範囲(既定 `PriceClass_200`)

## 出力

- `distribution_arn`: ディストリビューションの ARN
- `distribution_id`: ディストリビューションの ID
- `domain_name`: ディストリビューションのドメイン名
