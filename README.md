# practice-terraform

Terraform で AWS 上に環境を構築する演習用リポジトリである。

## ディレクトリ構成

演習ごとに `aws/<練習内容>/` を作り、その直下に `*.tf` を置く。各ディレクトリは独立したルートモジュールとして扱う。

```text
aws/
└── <練習内容>/
    ├── README.md
    ├── terraform.tf
    ├── backend.tf
    ├── providers.tf
    ├── main.tf
    ├── variables.tf
    ├── outputs.tf
    ├── locals.tf
    ├── diagrams/architecture.drawio
    └── images/architecture.png
```

## コーディング規約

Terraform 公式の標準構成に従う。

- [Style Guide](https://developer.hashicorp.com/terraform/language/style)
- [Standard Module Structure](https://developer.hashicorp.com/terraform/language/modules/develop/structure)

ファイルは次のように分割する。不要なファイルは作らない。

| ファイル | 内容 |
| --- | --- |
| `terraform.tf` | `terraform` ブロック(`required_version`、`required_providers`) |
| `backend.tf` | backend 設定 |
| `providers.tf` | `provider` ブロック |
| `main.tf` | resource と data source |
| `variables.tf` | variable(アルファベット順) |
| `outputs.tf` | output(アルファベット順) |
| `locals.tf` | local 値 |

`main.tf` が大きくなったら `network.tf`、`storage.tf`、`compute.tf` のように用途別に分割する。

コミット前に `terraform fmt` と `terraform validate` を実行する。

各演習ディレクトリの直下には `README.md` を置き、次の内容を書く。

- 何の練習か
- 構成図
- 各ファイルの説明
- 同じ構成を AWS コンソールで作る場合の設定手順
- Terraform での実行手順、確認方法、片付け、コスト

## 参考ドキュメント

`.tf` に書く名前は、Terraform 本体が決めたものと provider が決めたものに分かれる。
引数の一覧と意味は、次のページで調べる。

| 調べたいこと | ページ |
| --- | --- |
| AWS のリソースと data source の引数 | [AWS provider][ref-aws] |
| どのリソースでも使える引数(`for_each` など) | [メタ引数][ref-meta] |
| `filemd5` や `fileset` などの関数 | [組み込み関数][ref-func] |
| `resource` ブロックの書き方 | [resource ブロック][ref-res] |
| `init` や `plan` などのコマンド | [CLI コマンド][ref-cli] |

AWS provider のページでは、左のメニューでリソース名を検索する。
リソースごとの URL は次の形になる。`aws_s3_object` なら末尾は `s3_object` である。

```text
https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/<名前>
```

## 演習一覧

S3 から始め、1 ステップで 1 つだけ新しい概念を足す順に並べている。
手順、構成図、コンソールでの作り方は各ディレクトリの `README.md` に書いてある。

「時間課金」は、作っているあいだ時間単位で料金がかかるリソースである。
該当する演習は、終わったらその日のうちに `terraform destroy` する。

### フェーズ 1: S3 と Terraform の基本

| 演習 | 内容 | 時間課金 |
| --- | --- | --- |
| [00_init][00] | S3 バケットを 1 つ作り、基本の操作の流れを知る | — |
| [01_s3_basics][01] | バージョニング、暗号化、公開ブロックを設定する | — |
| [02_s3_lifecycle][02] | ライフサイクルポリシーで移行と削除を設定する | — |
| [03_remote_state][03] | state を S3 backend に移行し、ロックを確かめる | — |

### フェーズ 2: フロントエンド

| 演習 | 内容 | 時間課金 |
| --- | --- | --- |
| [04_static_site][04] | 非公開 S3 と CloudFront(OAC)で静的サイトを配信する | — |
| [05_cloudfront_extras][05] | キャッシュ、エラーページ、CloudFront Functions を足す | — |

### フェーズ 3: バックエンド

| 演習 | 内容 | 時間課金 |
| --- | --- | --- |
| [06_lambda][06] | Lambda、IAM ロール、ロググループ、関数 URL を作る | — |
| [07_vpc][07] | 2 AZ のパブリックサブネットだけの最小 VPC を作る | — |
| [08_alb_lambda][08] | ALB から Lambda を呼び、VPC エンドポイントの要否を確かめる | ALB |
| [09_dsql][09] | Aurora DSQL に Lambda から IAM 認証で接続する | — |
| [10_fullstack][10] | CloudFront、S3、ALB、Lambda、DSQL をモジュールで結合する | ALB |

### フェーズ 4: 監視

| 演習 | 内容 | 時間課金 |
| --- | --- | --- |
| [11_sqs][11] | SQS と DLQ のメッセージを Lambda で処理する | — |
| [12_alarm_slack][12] | CloudWatch アラームを SNS 経由で Slack に通知する | — |
| [13_budgets][13] | AWS Budgets の予算アラートを Slack に通知する | — |

### フェーズ 5: 可用性(マルチ AZ / マルチリージョン)

| 演習 | 内容 | 時間課金 |
| --- | --- | --- |
| [14_multi_az_network][14] | 2 AZ × 3 層のサブネットと NAT Gateway を作る | NAT |
| [15_asg_multi_az][15] | 複数 AZ の Auto Scaling Group を ALB の背後に置く | ALB、EC2 |
| [16_rds_multi_az][16] | RDS PostgreSQL をマルチ AZ にし、フェイルオーバーさせる | RDS |
| [17_multi_region_data][17] | S3 を東京から大阪へレプリケーションする | — |
| [18_cloudfront_failover][18] | オリジングループで別リージョンの S3 に切り替える | — |

### フェーズ 6: 運用(開発 PC からの DB 接続)

| 演習 | 内容 | 時間課金 |
| --- | --- | --- |
| [19_rds_bastion][19] | 必要なときだけ立てる踏み台で、開発 PC から RDS に接続する | RDS、EC2 |

### フェーズ 7: ネットワーク接続とセキュリティ

| 演習 | 内容 | 時間課金 |
| --- | --- | --- |
| [20_vpc_peering][20] | 2 つの VPC を VPC ピアリングでつなぐ | EC2 |
| [21_waf][21] | CloudFront の静的サイトに AWS WAF を付ける | WAF |
| [22_vpc_flow_logs][22] | VPC フローログを CloudWatch Logs と S3 に出力する | EC2 |
| [23_acm][23] | ACM の証明書で CloudFront に独自ドメインを付ける | — |

### フェーズ 8: 監査とログ

| 演習 | 内容 | 時間課金 |
| --- | --- | --- |
| [24_aws_config][24] | AWS Config で設定変更を記録し、ルールで評価する | — |
| [25_app_logs][25] | Lambda と EC2 のログを CloudWatch Logs に集める | EC2 |
| [26_log_level_alert][26] | 一定レベル以上のログを検出して通知する | — |

### フェーズ 9: API の入口と設計の流儀

同じ 4 つの操作を、API Gateway の有無と流儀を変えて 2 通りに作り、比べる。
最後に、公開する API に必要な守りを足す。

| 演習 | 内容 | 時間課金 |
| --- | --- | --- |
| [27_api_rpc_function_url][27] | API Gateway なし。パスで操作を表す RPC スタイル | — |
| [28_api_rest_api_gateway][28] | API Gateway あり。メソッドで操作を表す REST スタイル | — |
| [29_api_function_url_cognito][29] | 27 に WAF、Cognito の認証、認可を足す | WAF |

### 注意点

- どの演習も `terraform validate` までの確認であり、`apply` は未検証である。
- `09` と `10` は `plan` の前に Lambda レイヤーのビルド手順が必要である。
- `12` と `13` は Slack ワークスペースの認可をコンソールで 1 回行う。
- `23` は Route 53 のホストゾーンで管理する独自ドメインが必要である。
  - ドメインの登録料とホストゾーンの月額がかかる。
- `24` は AWS Config が有効なアカウントでは競合する。事前確認の手順に従う。
  - 記録した設定項目とルール評価の件数に応じて課金される。
- `21` の Web ACL は月額が時間按分でかかる。
- `19` の踏み台は variable で使うときだけ立ち上げる。

[00]: aws/00_init/
[01]: aws/01_s3_basics/
[02]: aws/02_s3_lifecycle/
[03]: aws/03_remote_state/
[04]: aws/04_static_site/
[05]: aws/05_cloudfront_extras/
[06]: aws/06_lambda/
[07]: aws/07_vpc/
[08]: aws/08_alb_lambda/
[09]: aws/09_dsql/
[10]: aws/10_fullstack/
[11]: aws/11_sqs/
[12]: aws/12_alarm_slack/
[13]: aws/13_budgets/
[14]: aws/14_multi_az_network/
[15]: aws/15_asg_multi_az/
[16]: aws/16_rds_multi_az/
[17]: aws/17_multi_region_data/
[18]: aws/18_cloudfront_failover/
[19]: aws/19_rds_bastion/
[20]: aws/20_vpc_peering/
[21]: aws/21_waf/
[22]: aws/22_vpc_flow_logs/
[23]: aws/23_acm/
[24]: aws/24_aws_config/
[25]: aws/25_app_logs/
[26]: aws/26_log_level_alert/
[27]: aws/27_api_rpc_function_url/
[28]: aws/28_api_rest_api_gateway/
[29]: aws/29_api_function_url_cognito/

[ref-aws]: https://registry.terraform.io/providers/hashicorp/aws/latest/docs
[ref-meta]: https://developer.hashicorp.com/terraform/language/meta-arguments
[ref-func]: https://developer.hashicorp.com/terraform/language/functions
[ref-res]: https://developer.hashicorp.com/terraform/language/block/resource
[ref-cli]: https://developer.hashicorp.com/terraform/cli/commands
