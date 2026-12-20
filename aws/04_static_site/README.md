# 04_static_site: 非公開 S3 と CloudFront で静的サイトを配信する

## 何の練習か

S3 バケットを非公開にしたまま、CloudFront 経由でだけ静的サイトを公開する。

- バケットポリシーを `aws_iam_policy_document` で組み立てる。
- `aws_s3_object` でローカルのファイルをアップロードする。
- data source で「Terraform が作らない既存のもの」を参照する。
- OAC(Origin Access Control)で S3 へのアクセスを CloudFront に限定する。

## 作るもの

- S3 バケット 1 つ(非公開、`force_destroy` 有効)
- S3 オブジェクト 1 つ(`index.html`)
- CloudFront の OAC 1 つ
- CloudFront ディストリビューション 1 つ
  - ドメインと証明書は既定の `*.cloudfront.net` を使う。
  - キャッシュポリシーは AWS マネージドの `Managed-CachingOptimized` を使う。
- バケットポリシー 1 つ
  - このディストリビューションからの `s3:GetObject` だけを許可する。

リクエストは「ブラウザ → CloudFront → S3」の順に流れる。
CloudFront は OAC の設定に従い、S3 へのリクエストに署名を付ける。
S3 はバケットポリシーで署名元のディストリビューションを確かめる。

## 構成図

![非公開の S3 バケットを CloudFront の OAC 経由で配信する構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider の設定(リージョンと `default_tags`)を定義する。
- `main.tf`: バケット、オブジェクト、OAC、ディストリビューション、
  バケットポリシーを定義する。data source もここに置く。
- `outputs.tf`: バケット名、ディストリビューション ID、確認用の URL を出力する。
- `site/index.html`: アップロードするサイトのトップページである。
- `diagrams/architecture.drawio`: 構成図のソースである。
- `images/architecture.png`: draw.io CLI で出力した画像である。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。画面の文言は変わることがある。
Terraform との違いを比べるための参考であり、演習では実行しない。

決めることは、次の 3 つである。

- どこから取ってくるか(手順 4、5)
- 利用者にどう返すか(手順 6 から 8)
- どの URL で公開するか(手順 9)

1. S3 のコンソールでバケットを作成する。
   - リージョンは「東京」にする。
   - パブリックアクセスのブロックは、既定の「すべてブロック」のままにする。
2. 作成したバケットを開き、`index.html` をアップロードする。
3. CloudFront のコンソールでディストリビューションの作成を始める。
4. オリジンに手順 1 のバケットを選ぶ。
   - オリジンは、CloudFront がファイルを取りに行く元の置き場所である。
     CloudFront はファイルを持たず、オリジンから取った写しを配る。
   - 静的ウェブサイトホスティングのエンドポイントは使わない。
     これはバケットを全世界に公開しないと動かない入口である。
     選択欄には `<バケット名>.s3.ap-northeast-1.amazonaws.com` の形のほうを選ぶ。
5. オリジンアクセスの設定で Origin Access Control を選び、OAC を新規作成する。
   - バケットは非公開なので、そのままでは CloudFront も読めない。
     OAC は、CloudFront が S3 に自分の身元を名乗るための仕組みである。
     入館証にあたり、バケット側は「この入館証を持つ相手だけ通す」と決める。
   - 署名の動作は「常に署名する」を選ぶ。
     S3 に取りに行くたびに、毎回必ず入館証を見せる設定である。
6. ビューワープロトコルポリシーを「HTTP を HTTPS にリダイレクト」にする。
   - ビューワーは、サイトを見に来る利用者のブラウザのことである。
   - `http://` で来たアクセスを、暗号化される `https://` に自動で移動させる。
7. キャッシュポリシーに `CachingOptimized` を選ぶ。
   - キャッシュポリシーは、取ってきた写しをどのくらい手元に置くかのルールである。
   - `CachingOptimized` は AWS が用意している既製のルールである。
     写しを長く保持し、なるべく S3 に取りに行かない。静的サイトに向く。
8. デフォルトルートオブジェクトに `index.html` を入力する。
   - `https://<ドメイン名>/` のように、ファイル名なしで来たときに返すファイルである。
   - 設定しないと、S3 に `/` という名前のファイルがないためエラーになる。
9. 代替ドメイン名と独自の証明書は設定しない。
   - 代替ドメイン名は、`www.example.com` のような自分のドメインのことである。
   - 設定しない場合は、CloudFront が割り当てる `<ID>.cloudfront.net` で公開される。
     HTTPS の証明書も、CloudFront が用意しているものが使われる。
   - 独自ドメインを付ける方法は `23_acm` で扱う。
10. ディストリビューションを作成する。
11. S3 のバケットの「アクセス許可」タブでバケットポリシーを編集する。
    - 手順 5 の「この入館証を持つ相手だけ通す」というルールを書く操作である。
    - CloudFront のコンソールが表示するポリシーをコピーして貼り付ける。
    - コンソールがバケットポリシーを自動で更新した場合、この手順は不要である。
12. ディストリビューションのデプロイが終わるのを待つ。
13. ディストリビューションのドメイン名をブラウザで開く。

片付けるときは、ディストリビューションを無効化し、反映を待ってから削除する。
続けて OAC を削除し、バケットを空にしてからバケットを削除する。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `plan`: `5 to add` になることを確認する。
  - data source は `plan` の時点で読み込まれ、追加の数には含まれない。
  - バケットポリシーの内容は `(known after apply)` と表示される。
    ディストリビューションの ARN が作成後に決まるためである。
- `apply`: ディストリビューションの作成に数分かかる。

## 確認

CloudFront 経由では表示でき、S3 への直接アクセスは拒否されることを確かめる。

```bash
curl -i "$(terraform output -raw site_url)"
curl -i "$(terraform output -raw s3_object_url)"
```

- 1 つ目は `200` と `index.html` の内容が返ることを確認する。
  - `content-type` が `text/html; charset=utf-8` であることも確認する。
- 2 つ目は `403`(`AccessDenied`)が返ることを確認する。
- `site_url` をブラウザで開き、ページが表示されることを確認する。
- コンソールでバケットの「アクセス許可」タブを開き、ポリシーの
  `Condition` にディストリビューションの ARN が入っていることを確認する。

次に、ファイルの変更が検知されることを確かめる。

1. `site/index.html` の本文を書き換える。
2. `terraform plan` を実行し、`aws_s3_object.index` が変更対象になることを確認する。
3. `terraform apply` を実行する。

CloudFront は古い内容をキャッシュしているため、すぐには表示が変わらない。
すぐに反映したいときは、キャッシュの無効化(invalidation)を実行する。

```bash
aws cloudfront create-invalidation \
  --distribution-id "$(terraform output -raw distribution_id)" \
  --paths "/*"
```

## 片付け

```bash
terraform destroy
```

- バケットは `force_destroy = true` のため、オブジェクトごと削除される。
- ディストリビューションは無効化してから削除されるため、数分かかる。

## コスト

時間課金のリソースはない。

- CloudFront: リクエスト数とデータ転送量に応じて課金される。
- S3: 保存容量とリクエスト数に応じて課金される。
- キャッシュの無効化: 無効化したパスの数に応じて課金されることがある。

数回アクセスして確認する程度であれば、利用量はごく小さい。
最新の料金と無料枠は公式の料金ページで確認する。
