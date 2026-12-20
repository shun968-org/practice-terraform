# alb

インターネット向けの ALB を作り、HTTP:80 のリクエストを Lambda 関数に転送する。

- セキュリティグループは、CloudFront のマネージドプレフィックスリストからの
  80 番だけを許可する。
- ALB が関数を呼び出すための権限(`aws_lambda_permission`)も作る。
- 証明書を扱わないため、HTTPS のリスナーは作らない。

## 入力

- `lambda_function_arn`: ターゲットにする Lambda 関数の ARN(必須)
- `lambda_function_name`: ターゲットにする Lambda 関数の名前(必須)
- `name`: 各リソースの Name タグに付ける名前(必須)
- `subnet_ids`: ALB を置くパブリックサブネットの ID(必須、2 AZ 以上)
- `vpc_id`: セキュリティグループを作る VPC の ID(必須)

## 出力

- `arn`: ALB の ARN
- `dns_name`: ALB の DNS 名
- `security_group_id`: ALB のセキュリティグループの ID
