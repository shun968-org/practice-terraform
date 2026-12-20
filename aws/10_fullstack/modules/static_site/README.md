# static_site

非公開の S3 バケットを作り、指定したディレクトリのファイルをアップロードする。

バケットポリシーは作らない。
読み取りを許可する相手(CloudFront)を知っている呼び出し側が設定する。

## 入力

- `bucket_prefix`: バケット名の prefix(必須)
- `source_dir`: アップロードするファイルを置いたディレクトリ(必須)
- `force_destroy`: 中身が残っていても削除できるようにするか(既定 `true`)

## 出力

- `bucket_arn`: バケットの ARN
- `bucket_id`: バケットの名前
- `bucket_regional_domain_name`: バケットのリージョン別ドメイン名
