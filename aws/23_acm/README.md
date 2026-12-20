# 23_acm: ACM の証明書で CloudFront に独自ドメインを付ける

> **前提**: Route 53 のパブリックホストゾーンで管理している独自ドメインを、
> 同じ AWS アカウントにすでに持っていること。
> この演習はドメインの登録もホストゾーンの作成も行わない。
> ドメインを持っていない場合、この演習は実行できない。

## 何の練習か

AWS Certificate Manager(ACM)でパブリック証明書を発行し、
CloudFront の静的サイトを独自ドメインの HTTPS で配信する。

- 証明書の要求、DNS 検証、発行待ち、CloudFront への関連付けの流れを知る。
- provider の `alias` を使い、証明書だけを `us-east-1` に作る。
- `domain_validation_options` を `for_each` で回して検証レコードを作る。
- `aws_acm_certificate_validation` で発行完了を待たせる方法を知る。
- `lifecycle` の `create_before_destroy` が必要になる理由を知る。
- Route 53 のエイリアスレコードで名前を CloudFront に向ける。

### DNS 検証と E メール検証

ACM は証明書を発行する前に、要求者がドメインを管理していることを確かめる。
方法は 2 つある。

- DNS 検証: ACM が指定する CNAME レコードをドメインの DNS に登録する。
- E メール検証: ドメインの管理用アドレス(`admin@` など)に届くメールの
  リンクを開いて承認する。

この演習は DNS 検証を使う。理由は次のとおりである。

- レコードの登録を Terraform で自動化できる。メールの受信環境が要らない。
- 更新を自動化できる(次項)。E メール検証は更新のたびに人の承認が要る。
- AWS は E メール検証を廃止していく方針を示し、DNS 検証を案内している。

### 検証用 CNAME レコードと自動更新

検証用レコードは次の形をしている。値は ACM が生成する。

```text
_<ランダムな文字列>.<ドメイン名>.  CNAME  _<ランダムな文字列>.acm-validations.aws.
```

- 「この名前に指定の値を登録できる」ことが、ドメインを管理している証明になる。
- 値は ACM の持つドメインを指しており、ACM は更新時にも同じレコードを確かめる。
- そのため次の 2 つを満たす間、ACM は期限前に証明書を自動で更新する。
  - 証明書が AWS のサービス(CloudFront など)で使用中である。
  - 検証用 CNAME レコードが残っていて、公開 DNS から引ける。
- 更新しても証明書の ARN は変わらない。CloudFront 側の作業は要らない。
- 検証用レコードを消すと自動更新が止まる。発行後も消してはいけない。
- `*.example.com` と `example.com` には同じ CNAME が指定される。
  - `certificate.tf` では先頭の `*.` を外した名前でまとめ、二重に作らない。

### リージョン

ACM の証明書はリージョンごとのリソースである。
使うサービスによって、証明書を置くリージョンが決まる。

- CloudFront: 必ず `us-east-1`。ほかのリージョンの証明書は選べない。
- ALB、API Gateway のリージョナルエンドポイント: そのリソースと同じリージョン。

この演習では S3 バケットを `ap-northeast-1` に置き、証明書だけを
`provider = aws.us_east_1` で `us-east-1` に作る。
Route 53 と CloudFront はグローバルサービスで、既定の provider で扱う。

### ワイルドカードと SAN

- 1 枚の証明書に複数の名前を載せられる。追加の名前を SAN と呼ぶ。
- `*.example.com` のようなワイルドカードも指定できる。
  - ワイルドカードは 1 階層だけに一致する。
  - `a.example.com` には一致し、`example.com` と `a.b.example.com` には一致しない。
- この演習では変数 `subject_alternative_names` で SAN を追加できる。
  - SAN は同じホストゾーン内の名前に限る(検証レコードを同じゾーンに作るため)。
  - SAN を足しても、CloudFront の代替ドメイン名は `domain_name` だけである。
  - SAN を変えると証明書は作り直しになる。発行済みの証明書の名前は変えられない。

### 証明書の使い方とエクスポート

- この演習で作る証明書は、既定の設定(エクスポート無効)である。
  - 秘密鍵は ACM が管理し、取り出せない。
  - CloudFront や ALB など、ACM と統合されたサービスに関連付けて使う。
- ACM には「エクスポート可能なパブリック証明書」という別の選択肢がある。
  - EC2 上の Web サーバーなど、統合サービス以外に証明書を置きたい場合に使う。
  - Terraform では `options` ブロックの `export` で指定する(既定は `DISABLED`)。
  - 料金は通常の証明書と扱いが異なる。使う前に ACM の料金ページを確認する。
  - この演習では扱わない。

### 外部で発行した証明書のインポート(説明のみ)

ほかの認証局で発行した証明書を ACM にインポートして使うこともできる。

- 証明書本体、秘密鍵、証明書チェーンを ACM に登録する。
- インポートした証明書も CloudFront で使う場合は `us-east-1` に登録する。
- インポートした証明書は ACM の自動更新の対象にならない。
  - 期限前に新しい証明書を自分で入手し、再インポートする必要がある。
- 秘密鍵を Terraform で扱うと state に残りうるため、扱いに注意が要る。

## 作るもの

- S3 バケット 1 つ(東京リージョン、非公開)と `index.html`
- CloudFront のオリジンアクセスコントロール(OAC)
- ACM のパブリック証明書 1 枚(`us-east-1`、DNS 検証)
- Route 53 の検証用 CNAME レコード(証明書に載せる名前ごと)
- CloudFront ディストリビューション 1 つ
  - 代替ドメイン名に `domain_name` を設定し、上の証明書を使う。
  - TLS の最低バージョンは `TLSv1.2_2021`(TLS 1.2 以上)とする。
- Route 53 のエイリアスレコード 2 つ(A と AAAA)

既存のホストゾーンは data source で参照するだけで、変更も削除もしない。
ゾーンに追加するのは、検証用 CNAME とエイリアスレコードだけである。

## 構成図

![ACM 証明書と Route 53 で CloudFront に独自ドメインを付ける構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: 既定の provider(東京)と、`us-east-1` 用の
  alias 付き provider を定義する。
- `locals.tf`: 2 つの provider で共通のタグと、オリジン ID を定義する。
- `variables.tf`: ホストゾーン名、サイトの FQDN、SAN の変数を定義する。
- `storage.tf`: S3 バケット、パブリックアクセスブロック、`index.html` の
  アップロード、CloudFront だけに読み取りを許すバケットポリシーを定義する。
- `certificate.tf`: ACM 証明書、検証用 CNAME レコード、
  発行完了を待つ `aws_acm_certificate_validation` を定義する。
- `cdn.tf`: OAC と CloudFront ディストリビューション
  (代替ドメイン名と証明書の設定を含む)を定義する。
- `dns.tf`: 既存ホストゾーンの data source と、
  CloudFront に向けるエイリアスレコード(A / AAAA)を定義する。
- `outputs.tf`: サイトの URL、証明書の ARN、検証レコードなどを出力する。
- `site/index.html`: 配信する静的ページである。
- `terraform.tfvars.example`: 変数の入力例である。
  `terraform.tfvars` にコピーして使う。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。Terraform との違いを比べるために載せる。

1. S3 を開き、東京リージョンに非公開のバケットを作る。
   パブリックアクセスのブロックはすべて有効のままにする。
2. バケットに `index.html` をアップロードする。
3. コンソール右上のリージョンを「米国東部(バージニア北部)」に切り替える。
4. Certificate Manager を開き、パブリック証明書をリクエストする。
5. ドメイン名にサイトの FQDN を入力する。SAN があれば追加する。
6. 検証方法に「DNS 検証」を選び、リクエストする。
7. 証明書の詳細を開く。状態が「保留中の検証」であることを確認する。
8. ドメインの一覧に CNAME の名前と値が表示される。
   Route 53 にレコードを作成する操作を選び、検証用レコードを登録する。
9. 状態が「発行済み」になるまで待つ。
10. CloudFront を開き、ディストリビューションを作成する。
    - オリジンに手順 1 のバケットを選ぶ。
    - オリジンアクセスに OAC を選び、新しい OAC を作る。
    - ビューワープロトコルポリシーを HTTPS へのリダイレクトにする。
    - 代替ドメイン名(CNAME)にサイトの FQDN を入力する。
    - カスタム SSL 証明書に、手順 9 で発行された証明書を選ぶ。
    - セキュリティポリシーに `TLSv1.2_2021` を選ぶ。
    - デフォルトルートオブジェクトに `index.html` を入力する。
11. 作成後、CloudFront が案内するバケットポリシーを S3 バケットに設定する。
12. Route 53 を開き、ホストゾーンにレコードを作成する。
    - レコード名にサイトの名前を入力し、タイプは A を選ぶ。
    - エイリアスを有効にし、向き先に手順 10 のディストリビューションを選ぶ。
    - 同じ内容でタイプ AAAA のレコードも作る。
13. ディストリビューションのデプロイが終わったら、ブラウザで開いて確認する。

手順 3 でリージョンを切り替え忘れると、手順 10 の証明書の選択肢に
証明書が現れない。これがコンソールでもっとも起きやすい失敗である。

片付けるときは作成と逆の順に行う。
ディストリビューションは無効化し、デプロイ完了後に削除する。
証明書は、ディストリビューションを削除した後でないと削除できない。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
cp terraform.tfvars.example terraform.tfvars
# terraform.tfvars を開き、zone_name と domain_name を自分の値にする。

terraform init
terraform plan
terraform apply
```

- `zone_name`: Route 53 のパブリックホストゾーン名(例: `example.com`)。
- `domain_name`: サイトに付ける FQDN(例: `acm.example.com`)。
  - 既存のレコードと重ならない、この演習専用の名前にする。
  - 同名の A / AAAA レコードがすでにあると、`apply` は失敗する。
- `plan` では、検証用レコードの名前と値が `(known after apply)` になる。
  証明書を要求して初めて ACM が値を決めるためである。
- `apply` は次の順に進み、完了まで時間がかかる。
  - 証明書の要求と検証用レコードの作成はすぐ終わる。
  - `aws_acm_certificate_validation` で発行を待つ。数分かかることが多い。
  - ディストリビューションの作成とデプロイに、さらに数分以上かかる。
- 発行待ちが長く続く場合は、次を確認する。
  - `zone_name` のゾーンが、そのドメインの権威 DNS として実際に使われているか。
    レジストラ側のネームサーバーが別のゾーンを向いていると検証は終わらない。
  - ドメインに CAA レコードがある場合、Amazon の認証局を許可しているか。

### 任意課題: SAN を追加する

`terraform.tfvars` に次を追加して `apply` する(名前は自分のドメインにする)。

```hcl
subject_alternative_names = ["*.acm.example.com"]
```

- `plan` で証明書が `must be replaced` になることを確認する。
- `create_before_destroy` により、新しい証明書の作成と検証が先に行われる。
  その後 CloudFront が付け替えられ、最後に古い証明書が削除される。
- `terraform output validation_records` で検証レコードの数の変化を見る。

## 確認

```bash
terraform output
```

- `site_url`、`certificate_arn`、`cloudfront_domain_name` などが表示される。
- `validation_records` で、検証用 CNAME の名前と値を確認する。

独自ドメインで HTTPS 接続できることを確認する。
`acm.example.com` は自分の `domain_name` に読み替える。

```bash
curl -I https://acm.example.com
curl -I http://acm.example.com
```

- HTTPS は `200` が返り、ヘッダーに `x-cache` や `via` が含まれる。
- HTTP は `301` で HTTPS にリダイレクトされる。
- 名前が引けない場合は、DNS の反映を少し待ってから再実行する。
  以前に同じ名前を引いて「存在しない」結果がキャッシュされていると長引く。

証明書の発行者と SAN を確認する。

```bash
curl -v https://acm.example.com -o /dev/null 2>&1 | grep -E 'subject|issuer'

openssl s_client -connect acm.example.com:443 \
  -servername acm.example.com </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -issuer -dates -ext subjectAltName
```

- `issuer` が Amazon の認証局であることを確認する。
- `subjectAltName` に `domain_name`(と追加した SAN)が載っていることを確認する。
- `-ext` を使えない古い `openssl` では、`-text` で全体を表示して探す。

`cloudfront.net` の名前でアクセスした場合と比べる。

```bash
CF=$(terraform output -raw cloudfront_domain_name)
curl -I "https://${CF}"
openssl s_client -connect "${CF}:443" -servername "${CF}" \
  </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -ext subjectAltName
```

- `cloudfront.net` の名前でも同じページが返る。独自ドメインを付けても、
  ディストリビューション本来の名前は使えるままである。
- ただし提示される証明書が違う。こちらは CloudFront 既定の
  `*.cloudfront.net` の証明書で、ACM で発行した証明書ではない。
- CloudFront は接続時の SNI(`-servername` の値)を見て証明書を出し分けている。
  `ssl_support_method = "sni-only"` はこの方式を指す。

コンソールでも確認する。

- リージョンを「米国東部(バージニア北部)」に切り替え、Certificate Manager を開く。
  - 証明書の状態が「発行済み」である。
  - 一覧で、証明書が使用中と表示される。
  - 詳細の関連リソースに、CloudFront ディストリビューションが表示される。
  - 詳細で、自動更新の対象と表示される(使用中かつ DNS 検証のため)。
- リージョンを東京にすると、証明書は一覧に表示されない。
  証明書がリージョンごとのリソースであることを確かめる。
- CloudFront のディストリビューションで、代替ドメイン名と
  カスタム SSL 証明書が設定されていることを確認する。
- Route 53 のホストゾーンで、検証用 CNAME と A / AAAA のエイリアスレコードを確認する。

## 片付け

```bash
terraform destroy
```

- Terraform は依存関係から削除の順序を決める。
  エイリアスレコードとディストリビューションを先に消し、その後に証明書を消す。
  使用中の証明書は削除できないが、この順序のため手作業は要らない。
- ディストリビューションの削除は、無効化とデプロイを待つため時間がかかる。
- バケットは `force_destroy = true` のため、ファイルが残っていても削除される。
- 途中でタイムアウトなどにより失敗した場合は、もう一度 `terraform destroy` を実行する。
- 証明書の削除が「使用中」で失敗する場合は、次を確認する。
  - コンソールで証明書の関連リソースを開き、何が使っているかを見る。
  - この演習の外で同じ証明書を別のリソースに付けていたら、先に外す。
  - 外した直後は反映に時間がかかることがある。少し待って再実行する。
- 検証用 CNAME レコードも `destroy` で削除される。
  - 検証用 CNAME の値は、アカウントとドメイン名の組で決まる。
  - 同じ名前の証明書を別に運用している場合、そのレコードを共有している。
    消すと、そちらの自動更新が止まる。練習専用の名前を使うこと。
- ホストゾーンとドメインはこのモジュールの管理外であり、削除されない。

## コスト

- ACM のパブリック証明書は、CloudFront などの統合サービスで使う場合、
  追加料金がかからない(ACM の料金ページで確認した)。
- ドメインの登録料(年額)と Route 53 ホストゾーンの月額は、
  この演習の有無にかかわらず発生する。モジュールの外にあり、`destroy` では消えない。
- Route 53 は DNS クエリ数にも課金される。
  AWS リソースを指すエイリアスレコードへのクエリの扱いは料金ページで確認する。
- CloudFront はリクエスト数と転送量に応じた従量課金である。
- S3 は保存量とリクエスト数に応じた従量課金で、この演習の量はごくわずかである。
- 時間課金のリソースは含まないが、確認が終わったら `terraform destroy` で
  このモジュールのリソースを削除する。
