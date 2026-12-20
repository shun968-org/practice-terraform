# 21_waf: CloudFront の静的サイトに AWS WAF を付ける

## 何の練習か

CloudFront で配信する静的サイトに AWS WAF(WAFv2)の Web ACL を付け、
ルールの書き方と動作の確かめ方を学ぶ。

- マネージドルール、レートベースルール、IP セットの 3 種類のルールを書く。
- Count(数えるだけ)と Block(拒否)の違いを、変数の切り替えで確かめる。
- ルールの `priority` と評価順の関係を知る。
- WAF のログを CloudWatch Logs に出力する。
- provider の `alias` を使い、1 つの構成で 2 つのリージョンにリソースを作る。
  - CloudFront 用の Web ACL は `us-east-1` にしか作れない。

## 作るもの

- 東京リージョン(既定の provider)
  - S3 バケット 1 つ(非公開、`index.html` を 1 つ置く)
  - CloudFront ディストリビューション 1 つ(OAC で S3 を読む)
    - ドメインは既定の `*.cloudfront.net` を使う。
- `us-east-1`(`alias` を付けた provider)
  - IP セット 1 つ(拒否する送信元の一覧。既定は空)
  - Web ACL 1 つ(scope は `CLOUDFRONT`、既定のアクションは Allow)
  - CloudWatch Logs のロググループ、リソースポリシー、WAF のログ設定

Web ACL のルールは次の 3 つである。`priority` の小さい順に評価される。

- `block-ip-set`(priority 0): IP セットに載っている送信元を拒否する。
  - 403 と独自の本文を返す。
- `rate-limit`(priority 1): 同じ IP からのリクエストが上限を超えたら拒否する。
  - 429 と独自の本文を返す。既定は 60 秒間に 100 リクエストである。
- `aws-common-rule-set`(priority 2): AWS マネージドルールの Core rule set である。
  - 既定では Count にしてあり、一致しても拒否しない。

Block か Allow になった時点で評価は終わり、後ろのルールは評価されない。
Count は評価を終わらせず、数えたうえで次のルールへ進む。

Web ACL とディストリビューションの関連付けは、ディストリビューション側の
`web_acl_id` に Web ACL の ARN を渡して行う。

ALB や API Gateway に付ける場合は、scope が `REGIONAL` の Web ACL を
対象リソースと同じリージョンに作る。
関連付けには `aws_wafv2_web_acl_association` を使う。この演習では実装しない。

## 構成図

![us-east-1 の Web ACL を CloudFront に関連付ける構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider を 2 つ定義する。
  - 既定(東京)と、`alias` が `us_east_1` のもの(`us-east-1`)である。
- `locals.tf`: リソース名の共通部分と、2 つの provider で共有するタグを定義する。
- `main.tf`: 守る対象の静的サイトを定義する。
  - S3 バケット、`index.html` のアップロード、OAC、CloudFront、バケットポリシー
- `waf.tf`: IP セットと Web ACL(3 つのルール、独自の応答本文)を定義する。
- `logging.tf`: WAF ログ用のロググループ、リソースポリシー、ログ設定を定義する。
- `variables.tf`: ルールの動作を切り替える変数を定義する。
  - `blocked_cidrs`: 拒否する IPv4 CIDR の一覧(既定は空)
  - `enable_logging`: WAF ログを出力するかどうか(既定は `true`)
  - `managed_rules_enforce`: マネージドルールで拒否するかどうか(既定は `false`)
  - `rate_limit`: レートベースルールの上限(既定は 100、最小は 10)
  - `rate_limit_window_sec`: 集計期間の秒数(既定は 60)
- `outputs.tf`: サイトの URL、Web ACL の名前と ARN、ロググループ名などを出力する。
- `site/index.html`: S3 に置く確認用のページである。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。
WAF のコンソールは新旧 2 つの画面があり、項目名や順序が異なる場合がある。
新しい画面では Web ACL を「保護パック(protection pack)」と表示する。

1. S3 のコンソールを東京リージョンで開き、バケットを作成する。
   - パブリックアクセスはすべてブロックのままにする。
2. 作成したバケットに `index.html` をアップロードする。
3. CloudFront のコンソールでディストリビューションを作成する。
   - オリジンに手順 1 のバケットを選ぶ。
   - オリジンアクセスに Origin Access Control を選び、新しく作成する。
   - デフォルトルートオブジェクトに `index.html` を指定する。
   - WAF の保護を有効にするかどうかの選択肢は、ここでは無効にしておく。
4. CloudFront が表示するバケットポリシーをコピーし、S3 のバケットに設定する。
5. WAF のコンソールを開き、IP セットを作成する。
   - 対象に CloudFront(グローバル)を選ぶ。
   - IP バージョンは IPv4 にし、アドレスは空のままにする。
6. WAF のコンソールで Web ACL を作成する。
   - 対象に CloudFront(グローバル)を選び、手順 3 のディストリビューションを
     関連付ける。
   - 既定のアクションは Allow にする。
7. Web ACL にルールを 3 つ追加し、次の順に並べる。
   - IP セットを参照するルール(アクションは Block)
   - レートベースルール(集計キーは送信元 IP、アクションは Block)
   - AWS マネージドルールグループの Core rule set
     - ルールグループのアクションを Count に上書きする設定にする。
8. CloudWatch のコンソールを `us-east-1` で開き、ロググループを作成する。
   - 名前は `aws-waf-logs-` で始める。保持期間は短くする。
9. WAF のコンソールで Web ACL のログ設定を開き、手順 8 のロググループを
   出力先に指定して有効にする。
10. CloudFront のディストリビューションのデプロイが終わるのを待ち、
    ドメイン名にブラウザでアクセスしてページが表示されることを確認する。

片付けるときは、ディストリビューションから Web ACL の関連付けを外してから、
Web ACL、IP セット、ロググループを削除する。
ディストリビューションは無効化してから削除し、最後にバケットを空にして削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- リソースごとの `provider = aws.us_east_1` の有無で、作成先のリージョンが決まる。
  - `plan` の結果で、WAF 関連のリソースがどちらの provider かを確認する。
- CloudFront のデプロイを待つため、`apply` は完了まで数分かかる。

マネージドルールを Block に切り替えるときは、変数を指定して再度 `apply` する。

```bash
terraform apply -var 'managed_rules_enforce=true'
```

`-var` を付けずに `apply` すると既定値(Count)に戻る。
複数の変数を続けて試す場合は `terraform.tfvars` に書くとよい。

## 確認

以降のコマンドで使う URL を変数に入れておく。

```bash
URL=$(terraform output -raw site_url)
curl -s -o /dev/null -w '%{http_code}\n' "$URL"
```

通常のリクエストに `200` が返ることを確認する。

### マネージドルール(Count と Block)

Core rule set に一致するリクエストを送る。

```bash
# クエリに XSS のパターンを含める(CrossSiteScripting_QUERYARGUMENTS)
curl -s -o /dev/null -w '%{http_code}\n' -G "$URL" \
  --data-urlencode 'q=<script>alert("hello")</script>'

# User-Agent ヘッダーを送らない(NoUserAgent_HEADER)
curl -s -o /dev/null -w '%{http_code}\n' -H 'User-Agent:' "$URL"
```

- 既定(Count)では、どちらも `200` が返る。一致は記録されるが拒否されない。
- `managed_rules_enforce=true` で `apply` したあとは、どちらも `403` が返る。
  - 本文は CloudFront の標準のエラーページである。
  - 変更の反映には少し時間がかかる。`200` のままなら 1 分ほど待って再試行する。

Count のときに一致が記録されていることは、後述のログやメトリクスで確認する。

### レートベースルール

同じ IP から上限(既定は 60 秒間に 100)を超えるリクエストを送る。

```bash
for i in $(seq 1 300); do
  curl -s -o /dev/null -w '%{http_code}\n' "$URL"
done | uniq -c
```

- 出力は、連続した同じステータスコードの回数である。
  - 途中から `429` に変わることを確認する。
- WAF は約 10 秒ごとにレートを確認する。
  - 上限を超えた直後のリクエストは通り、少し遅れて拒否が始まる。
  - 最後まで `200` のままなら、ループの回数を増やして再度実行する。
- 拒否中に本文を見ると、`waf.tf` で定義した文言が返る。

```bash
curl -s "$URL"
```

- リクエストを止めて集計期間が過ぎると、自動で `200` に戻る。

### IP セット

自分のグローバル IP を調べ、拒否リストに入れて `apply` する。

```bash
MYIP=$(curl -s https://checkip.amazonaws.com)
terraform apply -var "blocked_cidrs=[\"${MYIP}/32\"]"
curl -s -w '%{http_code}\n' "$URL"
```

- `403` と、`waf.tf` で定義した IP セット用の文言が返ることを確認する。
- レートベースルールより先に評価されるため、応答は `429` ではなく `403` になる。
- `-var` を付けずに `apply` し直すと IP セットが空に戻り、`200` が返る。
- IP セットは IPv4 だけを扱う。
  - IPv6 で接続すると一致しないため、ディストリビューションの IPv6 を無効にしている。

### サンプル、メトリクス、ログ

- サンプル: WAF のコンソールで対象に CloudFront(グローバル)を選び、
  Web ACL を開く。ルールごとに、一致したリクエストのサンプルと
  アクションを見られる。
- メトリクス: CloudWatch のコンソールを `us-east-1` で開く。
  - 名前空間 `AWS/WAFV2` に、ルールごとの `AllowedRequests`、
    `BlockedRequests`、`CountedRequests` が出る。
  - Count のときはマネージドルールの `CountedRequests` が増える。
- ログ: `us-east-1` のロググループに、リクエスト 1 件につき 1 件出力される。

```bash
aws logs tail "$(terraform output -raw waf_log_group_name)" \
  --region us-east-1 --since 10m
```

- `action` が最終的な結果、`terminatingRuleId` が評価を終わらせたルールである。
- Count で一致したリクエストは、`action` が `ALLOW` のまま、`labels` に
  `awswaf:managed:aws:core-rule-set:` で始まるラベルが付く。
- ログの出力には数分の遅れがある。

## 片付け

```bash
terraform destroy
```

- バケットは `force_destroy = true` のため、ファイルが残っていても削除される。
- CloudFront の無効化と削除を待つため、完了まで数分から十数分かかる。
- WAF がログ用のリソースポリシー `AWSWAF-LOGS` を自動で作ることがある。
  - `us-east-1` の CloudWatch Logs に残っていた場合は、手で削除してよい。

## コスト

作業が終わったら、その日のうちに `destroy` する。

- WAF: 次の 3 つに料金がかかる。空の状態でも Web ACL とルールの分は発生する。
  - Web ACL 1 つあたりの月額(時間按分)
  - ルール 1 つあたりの月額(時間按分)。マネージドルールグループも数える。
  - 検査したリクエスト数に応じた従量課金
- CloudWatch Logs: WAF のログの取り込み量と保存量に応じて料金がかかる。
  - 保持期間を 1 日にしている。`enable_logging=false` で出力を止められる。
- CloudFront と S3: リクエスト数、転送量、保存量に応じた従量課金である。
  - この演習のアクセス量ではごく小さい。

金額は着手時に公式の料金ページで確認する。
