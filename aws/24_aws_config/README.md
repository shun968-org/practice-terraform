# 24_aws_config: AWS Config で設定変更を記録しルールで評価する

> **注意: 既存の AWS Config があるリージョンでは apply しない。**
>
> カスタマー管理の設定レコーダーは、1 アカウントの 1 リージョンに 1 つしか作れない。
> Control Tower、Security Hub CSPM の導入、組織の設定などで、
> すでに AWS Config が有効なアカウントではこの演習が衝突する。
> 下の「事前確認」で空であることを確かめてから進める。
>
> 既存のレコーダーをこの演習の state に `import` してはならない。
> `terraform destroy` が、消すつもりのない記録まで止めて削除してしまう。

## 何の練習か

AWS Config でリソースの設定変更を記録し、ルールで準拠・非準拠を評価する。

- 設定レコーダー、配信チャネル、配信先バケットの関係を知る。
- 3 つを作る順序を `depends_on` で明示する。
- 配信先バケットに必要なバケットポリシーを書く。
- サービスリンクロールを「作る」か「既存を参照する」かを variable で切り替える。
- 記録するリソースタイプを絞って費用を抑える。
- マネージドルールを設定し、非準拠のリソースを直して準拠に変わるのを見る。

## 作るもの

AWS Config 本体

- サービスリンクロール `AWSServiceRoleForConfig`(既存を参照することもできる)
- 設定レコーダー(記録対象は S3 バケットとセキュリティグループだけ)
- 配信チャネルと、配信先の S3 バケット、バケットポリシー
- レコーダーの状態(記録の開始)

Config ルール(AWS マネージドルール)

- `S3_BUCKET_VERSIONING_ENABLED`: バケットのバージョニングが有効か
- `INCOMING_SSH_DISABLED`(ルール名は restricted-ssh):
  セキュリティグループが SSH を `0.0.0.0/0` や `::/0` に開けていないか

評価結果を見るためのサンプル

- 準拠のバケット(バージョニング有効)と、非準拠のバケット(バージョニングなし)
- サンプル用の VPC(サブネットもインターネットゲートウェイもない)
- 準拠のセキュリティグループ(SSH を VPC 内に限定)
- 非準拠のセキュリティグループ(SSH を `0.0.0.0/0` に許可)

非準拠のサンプルは、実害が出ないように作ってある。

- バケットは空で、パブリックアクセスのブロックは S3 の既定のまま有効である。
  外部に公開されるものはない。
- セキュリティグループはどのインスタンスにも付けない。
  置き場所の VPC には外部への経路がなく、ルールが許可する通信は発生しない。

### ロールの選び方

AWS のドキュメントは、サービスリンクロール `AWSServiceRoleForConfig` の利用を
推奨している。この演習もそれに従う。

- このロールはアカウントに 1 つだけ存在でき、すでにあると作成が失敗する。
- そこで `create_service_linked_role` で切り替える。
  - `true`(既定): Terraform が作る。`destroy` で削除する。
  - `false`: 既存のロールを data source で参照する。`destroy` しても残る。
- サービスリンクロールは S3 に書き込む権限を持たない。
  配信は `config.amazonaws.com` のサービスプリンシパルが行うため、
  配信先のバケットポリシーでの許可が必要である。

### 記録対象の絞り方

`recording_group` は次の組み合わせで書く。食い違うと作成がエラーになる。

- `all_supported = false`
- `include_global_resource_types = false`
- `resource_types` に記録したいタイプを列挙する。
- `recording_strategy` の `use_only` を `INCLUSION_BY_RESOURCE_TYPES` にする。

記録の頻度は `recording_frequency` で選ぶ。

- `CONTINUOUS`(既定): 変更のたびに記録する。この演習の確認はこちらで行う。
- `DAILY`: 1 日 1 回、前回と違いがあれば記録する。変更の反映を待つことになる。

## 構成図

![AWS Config の設定レコーダー、ルール、配信先バケットとサンプルの構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
- `locals.tf`: 名前の prefix、共通タグ、レコーダーに渡すロールの ARN を定義する。
- `variables.tf`: 事前確認のフラグ、ロールの切り替え、記録対象、
  記録頻度、サンプルを直すための値を定義する。
- `storage.tf`: 配信先の S3 バケットと、AWS Config に許可するバケットポリシーを
  定義する。
- `config.tf`: サービスリンクロール、設定レコーダー、配信チャネル、
  レコーダーの状態を定義する。
- `rules.tf`: 2 つの AWS マネージドルールを定義する。
- `samples.tf`: 準拠と非準拠のサンプル(バケット、VPC、セキュリティグループ)を
  定義する。
- `outputs.tf`: バケット名、セキュリティグループ ID、ルール名などを出力する。
- `terraform.tfvars.example`: `terraform.tfvars` のひな形である。
  コピーして事前確認のフラグを書き換える。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。
先に下の「事前確認」を済ませ、既存の AWS Config がないことを確かめる。

1. コンソールにサインインし、リージョンを「東京」にする。
2. サービス検索で「Config」を開き、セットアップ(手動の設定)を始める。
3. 記録方法で「特定のリソースタイプ」を選ぶ。
   `AWS S3 Bucket` と `AWS EC2 SecurityGroup` を追加し、頻度を「継続的」にする。
4. IAM ロールは、AWS Config のサービスリンクロールを使う設定を選ぶ。
5. 配信方法で、S3 バケットを新規作成する設定を選ぶ。
   コンソールが作るバケットには、必要なバケットポリシーが自動で付く。
6. ルールの選択画面で `s3-bucket-versioning-enabled` と `restricted-ssh` を
   検索して選ぶ。
7. 内容を確認して設定を完了する。レコーダーの記録が始まる。
8. S3 コンソールでバケットを 2 つ作る。
   片方だけ、作成時に「バケットのバージョニング」を有効にする。
9. VPC コンソールで VPC を 1 つ作る(VPC のみ、CIDR は `10.24.0.0/16`)。
10. 同じ VPC にセキュリティグループを 2 つ作る。
    インバウンドルールに SSH を追加し、送信元を片方は `10.24.0.0/16`、
    もう片方は `0.0.0.0/0` にする。どのインスタンスにも関連付けない。
11. Config コンソールの「ルール」で、評価結果が出るのを待つ。

片付けるときは、ルール、サンプルのリソース、レコーダーの順に消す。
レコーダーは Config コンソールの設定画面で記録を止められる。
レコーダーと配信チャネルそのものの削除は CLI で行う。
`delete-configuration-recorder` と `delete-delivery-channel` を使う。
最後に配信先のバケットを空にして削除する。

## Terraform での実行手順

### 事前確認

apply の前に、東京リージョンに既存の AWS Config がないことを確かめる。

```bash
aws configservice describe-configuration-recorders \
  --region ap-northeast-1
aws configservice describe-delivery-channels \
  --region ap-northeast-1
aws iam get-role --role-name AWSServiceRoleForConfig
```

- 1 つ目と 2 つ目が空の配列(`[]`)を返すなら、この演習を進めてよい。
- レコーダーか配信チャネルが 1 つでも表示されたら、**この演習を apply しない**。
  別の練習用アカウントを使う。
  - 配信チャネルも 1 リージョンに 1 つしか作れない。
  - サービスにリンクされたレコーダー(名前が `AWSConfigurationRecorderFor` で
    始まるもの)だけの場合も、費用と記録が重なるため避ける。
- 3 つ目がロールを返したら、サービスリンクロールはすでにある。
  `create_service_linked_role = false` を指定する。
  `NoSuchEntity` のエラーなら、既定の `true` のままでよい。

コード側の安全策は次の 2 つである。ただし、事前確認の代わりにはならない。

- `confirm_no_existing_recorder` を `true` にしないと `plan` が通らない。
- レコーダーと配信チャネルに演習専用の名前を付けている。
  別名の既存レコーダーがあれば、上限超過のエラーで作成が止まる。
  名前が同じだと既存の設定を上書きするため、`default` などの名前は使っていない。

### 実行

```bash
cp terraform.tfvars.example terraform.tfvars
# terraform.tfvars の confirm_no_existing_recorder を true にする。
# ロールが既存なら create_service_linked_role = false も有効にする。

terraform init
terraform plan
terraform apply
```

作成の順序は次のとおりである。参照だけでは決まらない部分を `depends_on` で補う。

1. ロール、配信先バケット、バケットポリシー
2. 設定レコーダー(まだ記録は始まらない)
3. 配信チャネル(レコーダーとバケットポリシーが必要)
4. レコーダーの状態(配信チャネルができてから記録を開始する)
5. Config ルール(レコーダーが必要)

## 確認

### 記録が始まったことを見る

```bash
aws configservice describe-configuration-recorder-status \
  --region ap-northeast-1
```

- `recording` が `true`、`lastStatus` が `SUCCESS` であることを確認する。
  開始の直後は `PENDING` のことがある。

### 記録された設定項目とタイムラインを見る

```bash
aws configservice list-discovered-resources \
  --resource-type AWS::S3::Bucket --region ap-northeast-1

aws configservice get-resource-config-history \
  --resource-type AWS::S3::Bucket \
  --resource-id "$(terraform output -raw noncompliant_bucket_name)" \
  --region ap-northeast-1
```

- 1 つ目で、記録されたバケットの一覧を見る。
  サンプルだけでなく、東京リージョンの既存のバケットもすべて記録される。
- 2 つ目で、そのバケットの設定項目(configuration item)の履歴を見る。
- コンソールでは Config の「リソース」でリソースを選び、
  「リソースタイムライン」を開く。設定の変更とルールの評価結果が時系列で並ぶ。
- 配信先バケットの `AWSLogs/<アカウント ID>/Config/` の下に、
  設定履歴のファイルが届く。配信は定期的にまとめて行われるため、すぐには届かない。

### ルールの評価結果を見る

```bash
aws configservice describe-compliance-by-config-rule \
  --region ap-northeast-1

aws configservice get-compliance-details-by-config-rule \
  --config-rule-name "$(terraform output -raw s3_versioning_rule_name)" \
  --compliance-types NON_COMPLIANT --region ap-northeast-1

aws configservice get-compliance-details-by-config-rule \
  --config-rule-name "$(terraform output -raw restricted_ssh_rule_name)" \
  --compliance-types NON_COMPLIANT --region ap-northeast-1
```

- 最初の評価は、ルールの作成から結果が出るまで数分かかることがある。
  結果が空、または `INSUFFICIENT_DATA` の場合は少し待って再実行する。
- 非準拠の一覧に、`terraform output` の `noncompliant_bucket_name` と
  `noncompliant_security_group_id` が含まれることを確認する。
- 準拠のサンプル(`compliant_*`)は一覧に含まれない。
  `--compliance-types COMPLIANT` に変えると、そちらに表示される。
- ルールはそのタイプの全リソースを評価する。
  配信先バケット自体や既存のバケットも、バージョニングがなければ非準拠になる。
- コンソールでは Config の「ルール」でルールを選ぶと、対象リソースの一覧が出る。

### 非準拠を直して準拠に変わるのを見る

`terraform.tfvars` に次を追加して `terraform apply` する。

```hcl
enable_sample_versioning = true
sample_ssh_cidr          = "203.0.113.10/32"
```

- `plan` で、バージョニングの追加とインバウンドルールの変更だけが出ることを確認する。
- 数分待ってから、上の `get-compliance-details-by-config-rule` を再実行する。
  2 つのサンプルが非準拠の一覧から消える。
- `get-resource-config-history` を再実行すると、設定項目が 1 つ増えている。
  タイムラインでは、変更の前後の差分と、評価が準拠に変わった時点を見られる。
- すぐに再評価させたいときは次を実行する。

```bash
aws configservice start-config-rules-evaluation \
  --config-rule-names \
  "$(terraform output -raw s3_versioning_rule_name)" \
  "$(terraform output -raw restricted_ssh_rule_name)" \
  --region ap-northeast-1
```

### 発展

この演習では扱わないが、AWS Config には次の機能もある。

- 高度なクエリ: 記録した設定を SQL に似た構文で検索する。
- 修復アクション: 非準拠のリソースを SSM Automation で自動的に直す。
- コンフォーマンスパック: ルールと修復アクションをまとめて配布する。
- アグリゲータ: 複数のアカウントやリージョンの結果を 1 か所に集める。

## 片付け

```bash
terraform destroy
```

- 作成と逆の順序で消える。
  ルールを消し、記録を止め、配信チャネル、レコーダーの順に削除する。
- 配信先バケットとサンプルのバケットは `force_destroy = true` にしてある。
  中身やバージョンが残っていても削除できる。
- `create_service_linked_role = true` で作ったロールも削除する。
  ほかのリージョンで AWS Config がこのロールを使っていると、削除は失敗する。
- 削除後に事前確認のコマンドを再実行し、レコーダーが残っていないことを確かめる。

## コスト

- 記録した設定項目(configuration item)の件数に応じて課金される。
  継続的な記録と日次の記録では単価が異なる。
- ルールの評価 1 回ごとに課金される。
- 配信先バケットには、保存したファイルの分だけ S3 の料金がかかる。
  この演習の量ではごくわずかである。
- VPC とセキュリティグループには料金がかからない。空のバケットも同様である。
- 記録対象を 2 つのタイプに絞っているが、
  東京リージョンの既存のバケットとセキュリティグループも記録と評価の対象になる。
- レコーダーが動いている間は、リソースが変わるたびに課金が続く。
  演習が終わったらその日のうちに `destroy` する。
- 最新の単価は AWS Config の料金ページで確認する。
