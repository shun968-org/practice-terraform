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
    └── locals.tf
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
- 各ファイルの説明
- 同じ構成を AWS コンソールで作る場合の設定手順
- Terraform での実行手順、確認方法、片付け、コスト

## 演習計画

S3 から始め、1 ステップで 1 つだけ新しい概念を足す。
各ステップは `aws/<番号>_<名前>/` に置き、終わったら `terraform destroy` で片付ける。

### フェーズ 1: S3 と Terraform の基本

- `00_init`: S3 バケットを 1 つだけ作る。
  - `init` → `plan` → `apply` → `destroy` の流れと state ファイルを学ぶ。
- `01_s3_basics`: バージョニング、暗号化、パブリックアクセスブロックを設定する。
  - variable / output / locals、`default_tags`、リソース間の参照を学ぶ。
- `02_s3_lifecycle`: ライフサイクルポリシーを設定する。
  - ストレージクラス移行、期限切れ削除、旧バージョン削除を扱う。
  - ネストしたブロックと `plan` の差分の読み方を学ぶ。
- `03_remote_state`: state 用 S3 バケットを作り、S3 backend に移行する。
  - `backend.tf`、state のロック、ローカルからの state 移行を学ぶ。

### フェーズ 2: フロントエンド

- `04_static_site`: 非公開 S3 と CloudFront(OAC)で静的サイトを配信する。
  - バケットポリシー、`aws_s3_object`、data source を学ぶ。
- `05_cloudfront_extras`: CloudFront の設定を拡張する。
  - キャッシュポリシー、カスタムエラーページ、CloudFront Functions を扱う。
  - `for_each` と `templatefile` を学ぶ。
  - 任意課題: Route 53 と ACM で独自ドメインを設定する(ドメイン代がかかる)。

### フェーズ 3: バックエンド

- `06_lambda`: Lambda、IAM ロール、ロググループ、関数 URL を作る。
  - `archive_file` と IAM ポリシードキュメントを学ぶ。
- `07_vpc`: 2 AZ のパブリックサブネットだけの最小 VPC を作る。
  - IGW、ルートテーブル、セキュリティグループを扱う。
  - `count` / `for_each` と `cidrsubnet` を学ぶ。
- `08_alb_lambda`: ALB から Lambda を呼び出す。
  - リスナー、ターゲットグループ、Lambda の呼び出し権限を学ぶ。
  - Lambda を VPC の外に置く場合と中に置く場合を variable で切り替える。
  - VPC 内の Lambda から S3 を読み、VPC エンドポイントの要否を確かめる。
- `09_dsql`: Aurora DSQL クラスターを作り、Lambda から IAM 認証で接続する。
  - `aws_dsql_cluster` と IAM 認証トークンを学ぶ。
- `10_fullstack`: CloudFront の `/api/*` を ALB に流し、`04`〜`09` を結合する。
  - モジュールへの切り出しとモジュールの入出力を学ぶ。

### フェーズ 4: 監視

- `11_sqs`: SQS、DLQ、Lambda コンシューマーを作る。
  - イベントソースマッピングと redrive ポリシーを学ぶ。
- `12_alarm_slack`: CloudWatch アラームを SNS 経由で Slack に通知する。
  - DLQ 滞留、Lambda エラー、ALB 5xx を監視する。
  - Slack 連携は Amazon Q Developer in chat applications を使う。
  - Slack ワークスペースの認可だけはコンソールで 1 回行う。
- `13_budgets`: AWS Budgets の予算アラートを同じ Slack 通知に流す。

### フェーズ 5: 可用性(マルチ AZ / マルチリージョン)

障害を起こして `12_alarm_slack` の通知を確認するため、監視の後に置く。

- `14_multi_az_network`: 2 AZ × 3 層のサブネットを作る。
  - AZ 数は variable で 3 に増やせるようにする。
  - 層は public / private / isolated とする。
  - NAT Gateway と S3 のゲートウェイ型 VPC エンドポイントを扱う。
  - NAT の「1 台共有」と「AZ ごと」を variable で切り替える。
  - `07_vpc` は最小構成のまま残し、差分を比べる。
- `15_asg_multi_az`: 複数 AZ の Auto Scaling Group を ALB の背後に置く。
  - 起動テンプレート、ヘルスチェック、AZ 間の分散を学ぶ。
  - インスタンス停止と ALB のゾーンシフトで AZ 障害を再現する。
- `16_rds_multi_az`: RDS PostgreSQL をマルチ AZ で構成する。
  - DB サブネットグループ、手動フェイルオーバー、エンドポイントの切り替わりを学ぶ。
  - 最初からマルチ AZ である DSQL との違いを比べる。
- `17_multi_region_data`: データを複数リージョンに置く。
  - S3 クロスリージョンレプリケーションを扱う。
  - provider の `alias` とレプリケーション用 IAM ロールを学ぶ。
- `18_cloudfront_failover`: CloudFront のオリジングループを設定する。
  - 東京のオリジンが落ちたら別リージョンの S3 に切り替える。
  - 任意課題: Route 53 のフェイルオーバールーティングを設定する(独自ドメインが必要)。

### フェーズ 6: 運用(開発 PC からの DB 接続)

- `19_rds_bastion`: 開発 PC から非公開の RDS に踏み台サーバ経由で接続する。
  - 踏み台は variable で必要なときだけ立ち上げ、使い終わったら消す。
  - 接続は SSM Session Manager のポートフォワードを使う。
  - SSH 鍵とインバウンドの開放を使わない。
  - `count` による条件付き作成、インスタンスプロファイルを学ぶ。
  - セキュリティグループ同士の参照を学ぶ。

### フェーズ 7: ネットワーク接続とセキュリティ

- `20_vpc_peering`: 2 つの VPC を VPC ピアリングでつなぐ。
  - CIDR が重ならない 2 つの VPC、ピアリング接続、双方向のルートを作る。
  - 各 VPC に小さな EC2 を置き、プライベート IP で疎通を確認する。
  - ピアリングは推移的に経路を渡さないことを学ぶ。
- `21_waf`: CloudFront の静的サイトに AWS WAF を付ける。
  - マネージドルール、レートベースルール、IP セットを扱う。
  - Count と Block の違い、WAF ログの出力を学ぶ。
  - CloudFront 用の Web ACL は `us-east-1` に作るため、provider の `alias` を使う。
- `22_vpc_flow_logs`: VPC フローログを CloudWatch Logs と S3 に出力する。
  - フローログ用の IAM ロール、ログの書式、集約間隔を扱う。
  - 小さな EC2 で通信を発生させ、ACCEPT と REJECT の記録を読む。
  - CloudWatch Logs Insights でログを検索する。
- `23_acm`: ACM で証明書を発行し、CloudFront に独自ドメインを付ける。
  - DNS 検証、Route 53 の検証レコードとエイリアスレコードを扱う。
  - 前提として、Route 53 のホストゾーンで管理する独自ドメインが必要である。
  - CloudFront 用の証明書は `us-east-1` に作る。

### フェーズ 8: 監査とログ

- `24_aws_config`: AWS Config でリソースの設定変更を記録し、ルールで評価する。
  - レコーダー、配信チャネル、配信先の S3 バケットを作る。
  - マネージドルールを設定し、わざと違反するリソースで非準拠を確認する。
  - 記録対象のリソースタイプを絞って費用を抑える。
  - レコーダーは 1 リージョンに 1 つしか作れない点に注意する。
- `25_app_logs`: アプリケーションログを CloudWatch Logs に集める。
  - Lambda の構造化ログ(JSON)とログレベルを扱う。
  - EC2 上のログファイルを CloudWatch エージェントで収集する。
  - 保持期間の設定と CloudWatch Logs Insights での検索を学ぶ。
- `26_log_level_alert`: 一定レベル以上のログを検出して通知する。
  - しきい値のレベル(既定は ERROR)以上を拾うメトリクスフィルターを作る。
  - ERROR は件数のしきい値、CRITICAL は 1 件で即時、と重大度で扱いを分ける。
  - アラームから SNS に通知する。
  - サブスクリプションフィルターと Lambda で、ログ本文を通知に含める。

### コストの方針

- NAT Gateway はフェーズ 5 まで作らない。ALB から呼ぶ Lambda は VPC の外に置く。
- DSQL は VPC を必要とせず従量課金のため、DB の学習は DSQL から始める。
- 時間課金のリソースを含むステップは、作業が終わったらその日のうちに `destroy` する。
  - ALB: `08`、`10`、`15`
  - NAT Gateway: `14`
  - EC2: `15`、`19`(踏み台は使うときだけ立ち上げる)、`20`、`22`、`25`
  - RDS: `16`、`19`
  - WAF の Web ACL: `21`(月額が時間按分でかかる)
- NAT Gateway は普段 1 台共有にし、AZ ごとの構成は確認時だけ切り替える。
- `24` は記録した設定項目とルール評価の件数に応じて課金される。
- `23` は独自ドメインの登録料と Route 53 ホストゾーンの月額がかかる。
- DSQL の料金は、着手時に公式ドキュメントで確認する。
