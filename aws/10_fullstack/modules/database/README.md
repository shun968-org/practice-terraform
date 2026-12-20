# database

Aurora DSQL のシングルリージョンクラスターを作る。

provider はエンドポイントを属性として返さないため、
クラスター ID とリージョンから組み立てて出力する。

## 入力

- `name`: クラスターの Name タグに付ける名前(必須)
- `deletion_protection_enabled`: 削除保護を有効にするか(既定 `false`)

## 出力

- `cluster_arn`: DSQL クラスターの ARN
- `cluster_identifier`: DSQL クラスターの ID
- `endpoint`: DSQL クラスターのエンドポイント(接続先ホスト名)
