# 10_fullstack: CloudFront の背後に静的サイトと API をまとめる

## 何の練習か

`04`〜`09` で個別に作った部品を 1 つの構成にまとめ、
部品をモジュールに切り出して入出力でつなぐ。

- ローカルモジュール(`modules/<名前>/`)の作り方と呼び出し方を知る。
- モジュールの variable(入力)と output(出力)でモジュール同士を
  つなぐ方法を知る。
- どのモジュールにも属さない設定をルートモジュールに置く判断を知る。
- CloudFront の 1 つのドメインで、パスによってオリジンを振り分ける方法を知る。

## 作るもの

```text
ブラウザー ──HTTPS──> CloudFront ─┬─ /*      ──> S3(非公開、OAC)
                                  └─ /api/*  ──HTTP──> ALB ──> Lambda ──> DSQL
```

- S3 バケット(非公開)と、サイトのファイル(`site/` 以下)
- CloudFront ディストリビューション(既定の `*.cloudfront.net` ドメイン)
  - 既定の振り分け先は S3 で、OAC で署名して読む。
  - `/api/*` は ALB に流し、キャッシュしない。
- VPC と 2 AZ のパブリックサブネット(ALB を置くためだけに作る)
- インターネット向け ALB(HTTP:80)と Lambda のターゲットグループ
- Lambda 関数(VPC の外)、レイヤー、実行ロール、ロググループ
- Aurora DSQL クラスター(シングルリージョン、削除保護なし)

NAT Gateway は作らない。Lambda を VPC の外に置くためである。

### CloudFront と ALB の間の制約

独自ドメインと証明書を持たないため、次の制約がある。

- CloudFront から ALB の間は HTTP であり、暗号化されない。
  - ブラウザーから CloudFront の間は HTTPS である。
  - HTTPS にするには、ALB に独自ドメインの ACM 証明書が必要である。
- ALB のセキュリティグループは、CloudFront のマネージドプレフィックスリスト
  (`com.amazonaws.global.cloudfront.origin-facing`)からの 80 番だけを許可する。
  - ALB の DNS 名を直接たたいても、接続できない。
  - ただし、許可しているのは「CloudFront 全体」の IP アドレス範囲である。
    他人のディストリビューションがこの ALB をオリジンにすれば届く。
  - 完全には保護されていない。本番では、CloudFront が付ける秘密の
    カスタムヘッダーを ALB で検査する方法や、ALB を内部向けにして
    CloudFront の VPC オリジンを使う方法を検討する。
- API に認証はない。URL を知っていれば誰でも訪問を記録できる。
  確認が終わったらすぐに片付ける。

## 構成図

![CloudFront が S3 と、ALB から Lambda と DSQL へ振り分ける構成](images/architecture.png)

## ファイル構成

ルートモジュール(このディレクトリ直下)は、モジュールをつなぐ役割だけを持つ。

- `terraform.tf`: Terraform 本体と provider(aws、archive)の
  バージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
  provider の設定はルートモジュールにだけ書く。
- `main.tf`: 6 つのモジュールを呼び出し、出力を別のモジュールの入力へ渡す。
  モジュールをまたぐ S3 バケットポリシーもここに定義する。
- `variables.tf`: リージョン、名前の prefix、VPC の CIDR を変数として定義する。
- `outputs.tf`: サイトと API の URL、ALB の DNS 名などを出力する。
- `site/index.html`: 静的サイトのページである。`/api/visits` を呼び出す。
- `site/style.css`: ページのスタイルシートである。
- `requirements.txt`: レイヤーに入れるライブラリ(`pg8000`)を指定する。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを
  記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `build/`: レイヤーの中身を置く作業用ディレクトリである。
  - `.gitignore` で除外しており、リポジトリには含まれない。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

モジュールは Standard Module Structure に従い、どれも同じ構成にする。

- `main.tf`: リソースと data source を定義する。
- `variables.tf`: モジュールの入力を定義する。
- `outputs.tf`: モジュールの出力を定義する。
- `terraform.tf`: モジュールが必要とする provider を宣言する。
- `README.md`: モジュールの役割と入出力を説明する。

各モジュールの役割は次のとおりである。

- `modules/static_site/`: 非公開の S3 バケットを作り、
  指定したディレクトリのファイルをアップロードする。
- `modules/cdn/`: CloudFront ディストリビューションと OAC を作る。
  S3 と ALB の 2 つのオリジンを持つ。
- `modules/network/`: VPC、パブリックサブネット、インターネットゲートウェイ、
  ルートテーブルを作る。
- `modules/alb/`: ALB、セキュリティグループ、リスナー、
  Lambda のターゲットグループと呼び出し権限を作る。
- `modules/api_function/`: Lambda 関数、レイヤー、実行ロール、
  ロググループを作る。
  - `modules/api_function/src/handler.py`: API の関数コードである。
    ALB のイベントを受け、DSQL に読み書きする。
  - `modules/api_function/build/`: `archive_file` が zip を出力する。
    `.gitignore` で除外している。
- `modules/database/`: DSQL クラスターを作り、エンドポイントを組み立てて
  出力する。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。
各部品の細かい手順は `04`、`06`〜`09` の README を参照する。

1. AWS マネジメントコンソールにサインインし、リージョンを「東京」にする。
2. 「Aurora DSQL」で、シングルリージョンのクラスターを削除保護なしで作る。
   エンドポイントと ARN を控える。
3. 「IAM」で、Lambda 用のロールを作る。
   手順 2 のクラスターへの `dsql:DbConnectAdmin` とログ出力を許可する。
4. 「Lambda」で、`pg8000` を入れたレイヤーを作る。
5. Python 3.13 の関数を作り、`modules/api_function/src/handler.py` の内容を
   デプロイする。
   - ハンドラーを `handler.handler` にし、レイヤーを追加する。
   - 環境変数 `DSQL_ENDPOINT` を設定し、タイムアウトを 15 秒にする。
6. 「VPC」で、VPC とインターネットゲートウェイを作る。
   異なる 2 つの AZ にパブリックサブネットを作り、ルートテーブルに
   インターネットゲートウェイへのデフォルトルートを追加する。
7. セキュリティグループを作り、インバウンドに HTTP(80)を追加する。
   送信元には CloudFront のマネージドプレフィックスリストを選ぶ。
8. 「EC2」のターゲットグループで、ターゲットタイプを Lambda 関数にして作り、
   手順 5 の関数を登録する。
   - 呼び出し権限は、コンソールが関数に自動で追加する。
9. ロードバランサーで、インターネット向けの ALB を作る。
   手順 6 のサブネットと手順 7 のセキュリティグループを選び、
   HTTP:80 のリスナーの転送先を手順 8 のターゲットグループにする。
10. 「S3」で、パブリックアクセスをすべてブロックしたバケットを作り、
    `site/` の中身をアップロードする。
11. 「CloudFront」で、手順 10 のバケットをオリジンにした
    ディストリビューションを作る。
    - オリジンアクセスに OAC を選び、デフォルトルートオブジェクトを
      `index.html` にする。
12. コンソールが表示するバケットポリシーを、S3 バケットに設定する。
13. ディストリビューションに、ALB の DNS 名をオリジンとして追加する。
    プロトコルは HTTP のみにする。
14. ビヘイビアを追加する。
    - パスパターンを `/api/*`、オリジンを ALB にする。
    - 許可する HTTP メソッドに POST を含むものを選ぶ。
    - キャッシュポリシーを CachingDisabled、
      オリジンリクエストポリシーを AllViewer にする。
15. ディストリビューションのデプロイが終わったら、ドメイン名を開いて確認する。

片付けるときは、作ったときの逆順に削除する。
CloudFront は無効化してデプロイが終わってから削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

最初に、レイヤーに入れるドライバーを `build/layer/python/` に用意する。
理由と各オプションの意味は `09_dsql` と同じである。

```bash
python3 -m pip install --no-compile \
  --target build/layer/python -r requirements.txt
```

続けて Terraform を実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `init` は provider に加えて、`modules/` 以下のモジュールを読み込む。
  - モジュールを追加したり `source` を変えたりしたら、`init` をやり直す。
- `plan` では、リソースのアドレスが `module.<名前>.<リソース>` の形になる。
- `apply` は CloudFront のデプロイを待つため、数分かかる。
- `build/layer/` がないと `plan` が失敗する。その場合は上のビルドをやり直す。

## 確認

```bash
terraform output
curl -s "$(terraform output -raw api_url)"
curl -s -X POST "$(terraform output -raw api_url)"
```

- `site_url` をブラウザーで開き、ページが表示されることを確認する。
  - 「訪問を記録する」を押すと、訪問回数が増える。
- `curl` の GET で訪問回数が返り、POST で 1 増えることを確認する。
- S3 と ALB に直接は届かないことを確認する。

```bash
BUCKET="$(terraform output -raw site_bucket_name)"
curl -s -o /dev/null -w '%{http_code}\n' \
  "https://${BUCKET}.s3.ap-northeast-1.amazonaws.com/index.html"
curl -s -m 5 "http://$(terraform output -raw alb_dns_name)/api/visits"
```

- 1 つ目は `403` になる。バケットが非公開であるためである。
- 2 つ目はタイムアウトする。セキュリティグループが CloudFront 以外からの
  接続を通さないためである。
- `terraform state list` で、リソースがモジュールごとに並ぶことを確認する。
- `site/` のファイルを書き換えて `apply` したあとは、
  CloudFront のキャッシュを削除すると、すぐに反映される。

```bash
aws cloudfront create-invalidation --paths '/*' \
  --distribution-id "$(terraform output -raw distribution_id)"
```

## 片付け

```bash
terraform destroy
```

- CloudFront の無効化と削除を待つため、`apply` より時間がかかる。
- バケットは `force_destroy` を有効にしており、中身ごと削除される。
- DSQL クラスターは削除保護を無効にしており、データごと削除される。
- `build/` は手元に残るため、不要なら `rm -rf build` で消す。

## コスト

**ALB は存在するだけで時間課金される。確認が終わったら、その日のうちに
`terraform destroy` する。**

- ALB: 時間課金と、処理量に応じた課金がある。
- パブリック IPv4 アドレス: ALB が使う分が時間課金される。
- CloudFront: リクエスト数とデータ転送量に応じた従量課金である。
- S3: 保存量とリクエスト数に応じた従量課金である。数ファイルではごく小さい。
- Lambda と CloudWatch Logs: 呼び出しとログ量に応じた従量課金である。
- DSQL: 時間課金はなく、処理量とストレージ量に応じた従量課金である。
- VPC、サブネット、インターネットゲートウェイ自体に料金はかからない。
- 具体的な単価と無料利用枠は、着手時に公式の料金ページで確認する。
