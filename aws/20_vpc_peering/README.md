# 20_vpc_peering: 2 つの VPC を VPC ピアリングでつなぐ

## 何の練習か

別々の VPC にある EC2 同士を、VPC ピアリングでプライベート IP のまま通信させる。

- ピアリング接続、双方向のルート、セキュリティグループの 3 つが揃って通信できると知る。
- requester(依頼側)と accepter(承認側)のモデルを知る。
- ピアリングは推移的に経路を渡さないことを知る。
- ほぼ同じ構成の VPC 2 つを、map と `for_each` で 1 回の定義にまとめる。

### requester と accepter

ピアリングは、片方の VPC が依頼し、もう片方が承認して初めて有効になる。

- この演習は同じアカウント・同じリージョンのため、`auto_accept = true` を使う。
  - 依頼と承認が `aws_vpc_peering_connection` 1 つで済む。
- 別アカウントまたは別リージョンの場合は、次の点が変わる(この演習では実装しない)。
  - 依頼側の `aws_vpc_peering_connection` で `auto_accept` を使えない。
  - 相手を `peer_owner_id`(別アカウント)や `peer_region`(別リージョン)で指定する。
  - 承認側に `aws_vpc_peering_connection_accepter` を別に定義する。
  - 承認側のリソースは、`alias` を付けた承認側の provider で作る。
  - DNS 解決オプションは `aws_vpc_peering_connection_options` で両側に設定する。

### ピアリングは推移的ではない

仮に 3 つ目の VPC c を作り、a と b、b と c をピアリングしたとする。
このとき a から c へは、b を経由して通信できない。
ピアリング接続は、つないだ 2 つの VPC の間の通信だけを運ぶためである。
a と c を通信させるには、a と c の間にもピアリング接続を作る必要がある。
VPC が増えると、必要な接続の数は組み合わせの数だけ増えていく。

### CIDR の重複

CIDR が重なる VPC 同士はピアリングできない。
宛先 IP がどちらの VPC のものか、ルートで区別できないためである。
あとでつなぐ可能性がある VPC は、最初から CIDR を分けて設計しておく。

### DNS 解決オプション

`allow_remote_vpc_dns_resolution` を有効にすると、名前解決の結果が変わる。
相手 VPC の EC2 のパブリック DNS 名を引いたときに、プライベート IP が返る。

- 無効の場合はパブリック IP が返り、通信がピアリングを通らない。
- 依頼側(`requester` ブロック)と承認側(`accepter` ブロック)のそれぞれで設定する。
- 両方の VPC で `enable_dns_hostnames` と `enable_dns_support` を有効にしておく。

### Transit Gateway との使い分け

VPC の数が多い場合や、オンプレミスとの接続もまとめたい場合は Transit Gateway が向く。
Transit Gateway は中央のハブを経由して VPC 同士をつなぐため、接続の数が増えにくい。
ただしアタッチメントごとに時間課金があり、通したデータ量にも料金がかかる。
2 つか 3 つの VPC をつなぐだけなら、ピアリングのほうが安く単純である。

## 作るもの

- VPC 2 つ(a: `10.20.0.0/16`、b: `10.21.0.0/16`)
- 各 VPC にインターネットゲートウェイ、パブリックサブネット 1 つ、ルートテーブル
- VPC ピアリング接続 1 つ(a が依頼側、b が承認側、DNS 解決オプションを有効化)
- 相手 VPC の CIDR をピアリング接続へ向けるルート(双方向)
- 各 VPC にセキュリティグループ(相手 VPC の CIDR から ICMP と HTTP を許可)
- 各 VPC に EC2 1 台(Amazon Linux 2023、`t4g.micro`、HTTP サーバーを起動)
- Session Manager 用の IAM ロールとインスタンスプロファイル

EC2 には SSH キーを使わず、Session Manager で接続する。
Session Manager を使うには、EC2 から SSM のエンドポイントへ出ていく経路が要る。
経路の候補は次の 3 つで、この演習ではコストが最も小さい 3 番目を選ぶ。

- プライベートサブネットと NAT Gateway: NAT Gateway に時間課金がかかる。
- プライベートサブネットとインターフェイス型 VPC エンドポイント:
  エンドポイントごとに時間課金がかかり、VPC 2 つ分が必要になる。
- パブリックサブネットとパブリック IP: 追加の課金はパブリック IPv4 アドレスだけである。

パブリック IP は付くが、セキュリティグループでインターネットからのインバウンドを
1 つも許可していないため、外からは到達できない。
本番では、プライベートサブネットに置く構成を選ぶことが多い。

## 構成図

![2 つの VPC を VPC ピアリングでつなぐ構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョン、`default_tags`)を定義する。
- `locals.tf`: 2 つの VPC の CIDR をまとめた map、相手 VPC の対応表、
  HTTP のポート番号を定義する。
- `network.tf`: VPC、インターネットゲートウェイ、サブネット、ルートテーブル、
  インターネット向けのルートを `for_each` で 2 つずつ定義する。
- `peering.tf`: VPC ピアリング接続と、相手 VPC 向けの双方向のルートを定義する。
- `security.tf`: セキュリティグループと、そのインバウンド・アウトバウンドのルールを定義する。
- `compute.tf`: AMI の参照、Session Manager 用の IAM ロール、EC2 を定義する。
- `variables.tf`: EC2 を作るかどうかとインスタンスタイプの変数を定義する。
- `outputs.tf`: インスタンス ID、プライベート IP、パブリック DNS 名、
  VPC の CIDR、ピアリング接続の ID を出力する。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。

1. コンソールにサインインし、リージョンを「東京」にする。
2. 「VPC」を開き、VPC を 2 つ作る。
   - CIDR は `10.20.0.0/16` と `10.21.0.0/16` にする。
   - 両方の VPC の設定で、DNS 解決と DNS ホスト名を有効にする。
3. 各 VPC にサブネットを 1 つずつ作る。
   - CIDR は `10.20.1.0/24` と `10.21.1.0/24` にし、同じ AZ を選ぶ。
4. インターネットゲートウェイを 2 つ作り、各 VPC に 1 つずつアタッチする。
5. 各 VPC にルートテーブルを作り、サブネットに関連付ける。
   - `0.0.0.0/0` をその VPC のインターネットゲートウェイへ向けるルートを追加する。
6. 「ピアリング接続」でピアリング接続を作る。
   - リクエスタに VPC a、アクセプタに VPC b(同じアカウント、同じリージョン)を選ぶ。
7. 作成したピアリング接続を選び、アクションからリクエストを承認する。
   - コンソールでは、同じアカウントでも承認の操作が要る。
8. ピアリング接続の DNS 設定を編集し、リクエスタ側とアクセプタ側の DNS 解決を有効にする。
9. 両方のルートテーブルに、相手 VPC の CIDR をピアリング接続へ向けるルートを追加する。
   - VPC a 側は `10.21.0.0/16`、VPC b 側は `10.20.0.0/16` を宛先にする。
10. 各 VPC にセキュリティグループを作る。
    - インバウンドに、相手 VPC の CIDR からの「すべての ICMP - IPv4」と HTTP を追加する。
    - アウトバウンドはデフォルト(すべて許可)のままにする。
11. 「IAM」で EC2 用のロールを作り、`AmazonSSMManagedInstanceCore` を付ける。
12. 「EC2」でインスタンスを各 VPC に 1 台ずつ起動する。
    - AMI は Amazon Linux 2023(arm64)、タイプは `t4g.micro` を選ぶ。
    - キーペアは「なし」にし、パブリック IP の自動割り当てを有効にする。
    - 手順 10 のセキュリティグループと、手順 11 のロールを指定する。
    - 高度な詳細で、メタデータのバージョンを「V2 のみ」にする。
    - HTTP サーバーを起動するスクリプトをユーザーデータに入れる(`compute.tf` を参照)。

片付けるときは、EC2、ピアリング接続、VPC、IAM ロールの順に削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `plan`: `28 to add` になることを確認する。
  - `aws_vpc.this["a"]` と `aws_vpc.this["b"]` のように、
    `for_each` のキーがアドレスに付くことを見る。
- `apply`: 確認に `yes` と答えると作成する。

EC2 を作らず、無料の部分(VPC、ピアリング、ルートなど)だけを作ることもできる。

```bash
terraform apply -var 'create_instances=false'
```

## 確認

`apply` のあと、SSM Agent が登録されるまで数分待つ。

### ピアリング接続の状態

コンソールの「VPC」→「ピアリング接続」で、ステータスが「アクティブ」であることを見る。
両方のルートテーブルに、相手の CIDR をピアリング接続(`pcx-...`)へ向けるルートがあることも見る。

### プライベート IP での疎通

```bash
terraform output instance_ids
terraform output instance_private_ips
```

インスタンス a に Session Manager で接続する。
コンソールの場合は、EC2 のインスタンス a を選び「接続」→「セッションマネージャー」を使う。
AWS CLI の場合は、Session Manager プラグインを入れたうえで次を実行する。

```bash
aws ssm start-session --target <インスタンス a の ID>
```

セッションの中で、インスタンス b のプライベート IP へ ping と curl を実行する。

```bash
ping -c 3 <インスタンス b のプライベート IP>
curl http://<インスタンス b のプライベート IP>/
```

- ping に応答があることを確認する。
- curl で `hello from vpc b` が返ることを確認する。

### DNS 解決オプションの確認

```bash
terraform output instance_public_dns
```

インスタンス a のセッションの中で、インスタンス b のパブリック DNS 名を引く。

```bash
getent hosts <インスタンス b のパブリック DNS 名>
```

パブリック IP ではなく、`10.21.1.x` のプライベート IP が返ることを確認する。

### 実験 1: 戻りのルートを消す

`peering.tf` の `aws_route.peer` の `for_each` を、a 側だけに書き換える。

```hcl
  for_each = { a = local.vpcs["a"] }
```

`terraform plan` で次の差分になることを確認し、`apply` する。

```text
  # aws_route.peer["b"] will be destroyed
Plan: 0 to add, 0 to change, 1 to destroy.
```

- インスタンス a から b への ping と curl が、どちらも応答なしになる。
  - 行きのパケットは b に届くが、b から `10.20.0.0/16` へ戻るルートがないためである。
- 確認できたら `for_each = local.vpcs` に戻して `apply` する。

### 実験 2: セキュリティグループのルールを消す

`security.tf` の `aws_vpc_security_group_ingress_rule.icmp` を
ブロックごとコメントアウトする。

```text
  # aws_vpc_security_group_ingress_rule.icmp["a"] will be destroyed
  # aws_vpc_security_group_ingress_rule.icmp["b"] will be destroyed
Plan: 0 to add, 0 to change, 2 to destroy.
```

- ping は応答なしになるが、curl は成功したままである。
  - ルートがあっても、セキュリティグループで許可した通信だけが通ると分かる。
- 確認できたらコメントアウトを戻して `apply` する。

## 片付け

```bash
terraform destroy
```

削除を妨げる設定は入れていないため、そのまま削除できる。
EC2 だけを消してピアリングを残す場合は、次を実行する。

```bash
terraform apply -var 'create_instances=false'
```

## コスト

- EC2 は起動している間、時間課金がかかる。
- EC2 に付けたパブリック IPv4 アドレスにも、2 つ分の時間課金がかかる。
- EBS のルートボリュームは、EC2 が存在する間、容量に応じて課金される。
- VPC ピアリング接続そのものには料金がかからない。
  - 同じ AZ 内のピアリング通信にはデータ転送料金がかからない。
  - AZ をまたぐピアリング通信にはデータ転送料金がかかる。
    この演習は 2 つのサブネットを同じ AZ に置いている。
- VPC、サブネット、ルートテーブル、インターネットゲートウェイ、
  セキュリティグループ、IAM ロールには料金がかからない。

演習が終わったら、その日のうちに `terraform destroy` を実行する。
