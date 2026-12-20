# api_function

ALB から呼ばれ、Aurora DSQL に読み書きする Lambda 関数を作る。
関数は VPC の外に置く。

- 実行ロールには、渡されたクラスターへの `dsql:DbConnectAdmin` と
  ログ出力だけを許可する。
- 関数のコードは `src/handler.py` にある。
- PostgreSQL ドライバーはレイヤーで追加する。
  レイヤーの中身は、呼び出し側が `pip` で `layer_source_dir` に用意する。

## 入力

- `dsql_cluster_arn`: 接続を許可する DSQL クラスターの ARN(必須)
- `dsql_endpoint`: 接続先の DSQL クラスターのエンドポイント(必須)
- `layer_source_dir`: レイヤーにするディレクトリ(必須)
  - 直下に `python/` があり、その中にドライバーを入れておく。
- `name`: Lambda 関数の名前(必須)
- `log_retention_in_days`: ロググループの保持日数(既定 `7`)

## 出力

- `function_arn`: Lambda 関数の ARN
- `function_name`: Lambda 関数の名前
- `role_arn`: Lambda 実行ロールの ARN
