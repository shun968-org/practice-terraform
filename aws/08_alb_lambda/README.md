# 08_alb_lambda: ALB から Lambda 関数を呼び出す

## 何の練習か

インターネット向けの ALB を作り、HTTP リクエストを Lambda 関数に転送する。
あわせて、Lambda を VPC の外に置く場合と中に置く場合の 2 つのパターンを
切り替え、VPC エンドポイントが必要になる場面を確かめる。

- ALB、リスナー、ターゲットグループの役割と関係を知る。
- ターゲットタイプが `lambda` のターゲットグループを作る。
- `aws_lambda_permission` で ELB に関数の呼び出しを許可する。
- 参照だけでは決まらない作成順序を `depends_on` で明示する。
- `main.tf` を用途別(`network.tf`、`compute.tf`、`storage.tf`)に分割する。
- bool の変数と `count`、条件式で、作るリソースと設定を切り替える。
- Lambda を VPC に接続し、S3 のゲートウェイ型 VPC エンドポイントを作る。

### VPC エンドポイントが要る場合と要らない場合

- ALB から Lambda を呼び出す経路には要らない。
  - ALB は VPC のネットワークではなく、Lambda のサービス API 経由で関数を呼ぶ。
  - 関数が VPC の外にあっても中にあっても同じである。
- VPC の外にある Lambda が AWS の API を呼ぶ場合も要らない。
  - VPC に接続していない関数は、もともとインターネットに出られる。
- インターネットへの経路がないサブネットの中から AWS の API を呼ぶ場合に要る。
  - VPC に接続した Lambda や、プライベートサブネットの EC2 がこれに当たる。
  - NAT Gateway を置くか、呼びたいサービスの VPC エンドポイントを作る。
- VPC エンドポイントには 2 つの型がある。
  - ゲートウェイ型: S3 と DynamoDB だけにある。ルートテーブルにルートを足す。
  - インターフェイス型: それ以外のサービスで使う。サブネットに ENI を置く。
- VPC エンドポイントは `14_multi_az_network` と `19_rds_bastion` でも扱う。

## 作るもの

- ALB と Lambda 用の最小の VPC(`07_vpc` と同じ考え方)
  - 2 つの AZ のパブリックサブネット、IGW、ルートテーブル(ALB 用)
  - 2 つの AZ のプライベートサブネットと、デフォルトルートのないルートテーブル
  - HTTP(80)だけを受け付ける ALB 用のセキュリティグループ
  - アウトバウンドの HTTPS(443)だけを許可する Lambda 用のセキュリティグループ
- S3 バケット 1 つと、テキストのオブジェクト 1 つ(`message.txt`)
- Lambda 関数 1 つ(`06_lambda` と同じ考え方)
  - S3 のオブジェクトを読み、関数の置き場所と読み取りの結果を返す。
  - 実行ロールとロググループ(保持期間 7 日)
- インターネット向けの ALB 1 つ
- HTTP(80)のリスナー 1 つ
- ターゲットタイプが `lambda` のターゲットグループ 1 つと、関数の登録
- ELB に関数の呼び出しを許可する権限

2 つの変数で、次の 3 つの状態を切り替える。どちらもデフォルトは `false` である。

- 状態 1(デフォルト): Lambda を VPC の外に置く。
- 状態 2(`lambda_in_vpc=true`): Lambda をプライベートサブネットに接続する。
- 状態 3(`enable_s3_endpoint=true` も指定): さらに S3 の
  ゲートウェイ型 VPC エンドポイントを作り、プライベートのルートテーブルに関連付ける。

プライベートサブネットと Lambda 用のセキュリティグループは、料金がかからないため
どの状態でも作る。変数で変わるのは、関数の VPC 設定とエンドポイントの有無だけである。

この演習は単独で完結する。`06_lambda` や `07_vpc` の state は参照しない。
独自ドメインと HTTPS は扱わない。通信は暗号化されない HTTP である。
NAT Gateway は作らない。

## 構成図

![ALB が VPC の外または中の Lambda を呼び、Lambda が S3 を読む構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と provider(aws、archive)のバージョン制約を定義する。
- `providers.tf`: AWS provider のリージョンと `default_tags` を定義する。
- `locals.tf`: 名前の prefix、関数名、使う AZ の数を定義する。
- `main.tf`: ALB、ターゲットグループ、リスナー、呼び出し権限、関数の登録を定義する。
- `network.tf`: VPC、パブリックとプライベートのサブネット、IGW、ルートテーブル、
  セキュリティグループ、S3 のゲートウェイ型 VPC エンドポイントを定義する。
- `compute.tf`: zip の作成、Lambda 関数(VPC 設定を含む)、実行ロールと
  その権限、ロググループを定義する。
- `storage.tf`: Lambda が読み取る S3 バケットとオブジェクトを定義する。
- `variables.tf`: 2 つのパターンを切り替える変数、許可する送信元の CIDR、
  ログの保持日数、VPC の CIDR を定義する。
- `outputs.tf`: ALB の DNS 名と URL、関数名、バケット名、ロググループ名、
  プライベートのルートテーブルとエンドポイントの ID などを出力する。
- `src/handler.py`: Lambda 関数の本体である。S3 のオブジェクトを読み、
  ALB が要求する形のレスポンスを返す。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `build/hello.zip`: `archive_file` が作る zip である。
  - `plan` や `apply` のたびに生成される。コミットしない。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。

まず、状態 1(Lambda を VPC の外に置く)を作る。

1. AWS マネジメントコンソールにサインインし、リージョンを「東京」にする。
2. `07_vpc` の手順で、2 つの AZ にパブリックサブネットを持つ VPC を作る。
   - VPC の設定で、DNS 解決と DNS ホスト名を有効にする。
3. その VPC にセキュリティグループを作る。
   - インバウンドルールに HTTP を追加し、送信元を `0.0.0.0/0` にする。
4. S3 でバケットを作り、`Hello from S3` と書いた `message.txt` をアップロードする。
5. `06_lambda` の手順で Lambda 関数を作る。
   - 関数 URL は有効にしない。VPC にも入れない。
   - コードには、このディレクトリの `src/handler.py` の内容を使う。
   - 環境変数 `BUCKET_NAME` にバケット名、`OBJECT_KEY` に `message.txt`、
     `LAMBDA_IN_VPC` に `false` を設定する。
   - タイムアウトを 15 秒にする。
   - 実行ロールに、手順 4 のオブジェクトへの `s3:GetObject` を許可する。
6. サービス検索で「EC2」を開き、ターゲットグループの作成を始める。
7. ターゲットタイプに Lambda 関数を選び、名前を入力する。
8. ターゲットの登録で、手順 5 の関数を選び、ターゲットグループを作成する。
9. ロードバランサーの作成を始め、Application Load Balancer を選ぶ。
10. スキームにインターネット向けを選ぶ。
11. ネットワークで手順 2 の VPC と 2 つのパブリックサブネットを選ぶ。
12. セキュリティグループに手順 3 のものを選ぶ。
13. リスナーを HTTP の 80 番にし、転送先に手順 7 のターゲットグループを選ぶ。
14. ロードバランサーを作成し、状態がアクティブになるまで待つ。
15. ロードバランサーの DNS 名に `http://` を付けてブラウザで開く。

コンソールは、手順 8 で関数を登録するときに呼び出し権限を自動で追加する。
Terraform では `aws_lambda_permission` として自分で定義する。

次に、状態 2(Lambda を VPC に接続する)に変える。

1. VPC の画面で、2 つの AZ にサブネットを 1 つずつ追加する。
2. ルートテーブルを新しく作り、手順 1 の 2 つのサブネットを関連付ける。
   - ルートは追加しない。VPC 内のローカルルートだけを持つ状態にする。
3. セキュリティグループを作る。インバウンドルールは追加しない。
   - アウトバウンドルールは HTTPS(443)、送信先 `0.0.0.0/0` だけにする。
4. Lambda 関数の実行ロールに、管理ポリシー
   `AWSLambdaVPCAccessExecutionRole` をアタッチする。
5. Lambda 関数の「設定」タブで VPC の編集を開く。
6. VPC、手順 1 の 2 つのサブネット、手順 3 のセキュリティグループを選び、保存する。
7. 環境変数 `LAMBDA_IN_VPC` を `true` に変える。
8. 関数の更新が終わるまで待ち、ALB の URL を開き直す。

最後に、状態 3(S3 のゲートウェイ型 VPC エンドポイントを作る)に変える。

1. VPC の画面でエンドポイントの作成を始める。
2. サービスのカテゴリに AWS のサービスを選ぶ。
3. サービスの一覧から、タイプが Gateway の `com.amazonaws.ap-northeast-1.s3` を選ぶ。
4. VPC を選び、ルートテーブルに状態 2 の手順 2 のものを選ぶ。
5. ポリシーはフルアクセスのままにして、エンドポイントを作成する。
6. そのルートテーブルに、S3 のプレフィックスリスト宛てのルートが増えたことを確認する。
7. ALB の URL を開き直す。

片付けるときは、ロードバランサー、ターゲットグループ、Lambda 関数、
VPC エンドポイント、ロググループ、IAM ロール、S3 バケット、VPC の順に削除する。
ロードバランサーを消し忘れると課金が続くため、最初に削除する。
IAM ロールは、Lambda 関数を削除して ENI が消えてから削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。
同じ state のまま変数だけを変えて、3 つの状態を順に `apply` する。
それぞれの `apply` のあとに「確認」の `curl` を実行して結果を比べる。

状態 1: Lambda を VPC の外に置く(デフォルト)。

```bash
terraform init
terraform plan
terraform apply
```

- `plan`: `30 to add` になることを確認する。
- `apply`: 確認に `yes` と答えると作成する。ALB の作成には数分かかる。

状態 2: Lambda を VPC のプライベートサブネットに接続する。

```bash
terraform apply -var="lambda_in_vpc=true"
```

- `plan` の表示が `0 to add, 1 to change, 0 to destroy` になることを確認する。
  - 変わるのは関数の `vpc_config` と環境変数だけで、関数は置き換えにならない。
- Lambda が ENI を用意するため、関数の更新に数分かかることがある。

状態 3: S3 のゲートウェイ型 VPC エンドポイントを追加する。

```bash
terraform apply -var="lambda_in_vpc=true" -var="enable_s3_endpoint=true"
```

- `plan` の表示が `1 to add, 0 to change, 0 to destroy` になることを確認する。

変数を外して `terraform apply` を実行すると、状態 1 に戻る。
関数を VPC から外したあと、Lambda が ENI を削除するまでに時間がかかる。

ALB にアクセスできる送信元を自分の IP アドレスだけに絞る場合は、変数を足す。

```bash
terraform apply -var="ingress_cidr=<自分のグローバル IP>/32"
```

## 確認

3 つの状態のそれぞれで、同じコマンドを実行する。

```bash
curl "$(terraform output -raw alb_url)"
curl "$(terraform output -raw alb_url)foo/bar"
```

- どの状態でも HTTP 200 と、リクエストしたパスを含む JSON が返る。
  - 作成直後は DNS 名が引けないことがある。その場合は少し待って再実行する。
- 状態 1 では、次の値が返ることを確認する。
  - `"lambda_in_vpc": false`、`"s3_read": "ok"`、
    `"s3_content": "Hello from S3"`
  - VPC の外の Lambda は、エンドポイントがなくても S3 を読める。
- 状態 2 では、応答までに数秒かかり、次の値が返ることを確認する。
  - `"lambda_in_vpc": true`、`"s3_read": "failed"`、
    `"s3_error": "ConnectTimeoutError"`
  - 応答が返るので、ALB から VPC 内の Lambda への呼び出しは届いている。
    この経路にエンドポイントは要らない。
  - プライベートサブネットに S3 への経路がないため、読み取りだけが失敗する。
- 状態 3 では、次の値が返ることを確認する。
  - `"lambda_in_vpc": true`、`"s3_read": "ok"`、
    `"s3_content": "Hello from S3"`
  - エンドポイントのルートができ、VPC 内の Lambda が S3 を読めるようになった。
  - エンドポイントを足したり外したりした直後は、反映まで少し待つ。
    外した直後は `s3_error` が `ReadTimeoutError` になることがある。

```bash
aws ec2 describe-route-tables \
  --route-table-ids "$(terraform output -raw private_route_table_id)" \
  --query "RouteTables[0].Routes"
aws lambda get-function-configuration \
  --function-name "$(terraform output -raw function_name)" \
  --query "VpcConfig"
```

- `describe-route-tables` で、プライベートのルートテーブルを確認する。
  - 状態 1 と 2 では、VPC 内のローカルルートだけである。
  - 状態 3 では、宛先がプレフィックスリスト(`pl-` で始まる ID)で、
    ゲートウェイが VPC エンドポイント(`vpce-` で始まる ID)のルートが増える。
- `get-function-configuration` で、関数の VPC 設定を確認する。
  - 状態 1 ではサブネットが空で、状態 2 と 3 では 2 つのサブネットが入る。

```bash
aws logs tail "$(terraform output -raw log_group_name)"
aws lambda get-policy \
  --function-name "$(terraform output -raw function_name)"
aws elbv2 describe-target-health \
  --target-group-arn "$(terraform output -raw target_group_arn)"
```

- `logs tail` で、ALB 経由の呼び出しが記録されていることを確認する。
  - CloudWatch Logs のエンドポイントは作っていない。状態 2 でも関数の
    ログが出ているかどうかを見て、ログの出力に経路が要るかを確かめる。
- `get-policy` で、プリンシパルが `elasticloadbalancing.amazonaws.com` であり、
  条件でターゲットグループの ARN に限定されていることを確認する。
- `describe-target-health` で、関数が登録されていることを確認する。
  - Lambda ターゲットのヘルスチェックはデフォルトで無効である。
- `terraform graph` の出力で、`aws_lb_target_group_attachment.lambda` から
  `aws_lambda_permission.alb` への依存があることを確認する。

## 片付け

```bash
terraform destroy
```

どの状態からでも、変数を付けずに実行してよい。
`destroy` は変数の値に関係なく、state にあるものをすべて削除する。

ALB は時間課金のため、確認が終わったらその日のうちに必ず実行する。
実行後、コンソールの EC2 のロードバランサー一覧が空であることを確認する。

Lambda を VPC に接続していた場合は、時間がかかることがある。
Lambda がサブネットに作った ENI は、関数を削除したり VPC から外したりしても
すぐには消えず、削除に最大で 20 分ほどかかる。
その間、セキュリティグループやサブネットの削除が待たされる。
`destroy` が長く止まって見えても、中断せずに待つ。

S3 バケットは `force_destroy = true` のため、オブジェクトごと削除される。

## コスト

- ALB: 存在している時間に応じた時間課金と、処理量に応じた従量課金である。
  - リクエストがなくても料金がかかり続ける。その日のうちに `destroy` する。
  - Lambda を VPC の外に置いても中に置いても変わらない。
- パブリック IPv4 アドレス: ALB が AZ ごとに使うアドレスに時間課金がかかる。
- VPC エンドポイント: ゲートウェイ型(S3、DynamoDB)には追加料金がかからない。
  - インターフェイス型は、存在している時間に応じた時間課金と、
    処理したデータ量に応じた従量課金がかかる。この演習では作らない。
- Lambda: リクエスト数と実行時間に応じた従量課金である。
- S3: 保存量とリクエスト数に応じた従量課金である。小さなオブジェクト 1 つだけである。
- CloudWatch Logs: 取り込んだログの量と保存量に応じた従量課金である。
- VPC、サブネット、IGW、ルートテーブル、セキュリティグループそのものに
  料金はかからない。
