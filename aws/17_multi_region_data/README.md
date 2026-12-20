# 17_multi_region_data: データを複数リージョンに置く

## 何の練習か

1 つのルートモジュールから複数のリージョンにリソースを作り、
データをリージョン間で複製する。

- provider の `alias` で、リージョンごとの provider を使い分ける。
- S3 クロスリージョンレプリケーション(CRR)を設定する。
- S3 がレプリケーションに使う IAM ロールを作る。
- レプリケーションが非同期であることと、削除の扱いを確認する。

## 作るもの

- レプリケーション元のバケット(東京 `ap-northeast-1`、バージョニング有効)
- レプリケーション先のバケット(大阪 `ap-northeast-3`、バージョニング有効)
- レプリケーション用の IAM ロールとインラインポリシー
- 元のバケットのレプリケーション設定(全オブジェクト、削除マーカーも複製)

### provider の alias

provider ブロックは 1 つにつき 1 リージョンしか扱えない。
そこで provider を 2 つ定義し、2 つ目に `alias = "secondary"` を付ける。

- `provider` を書かないリソースは、alias のない provider(東京)で作られる。
- `provider = aws.secondary` と書いたリソースは、大阪に作られる。

provider の `region` には variable を使えるが、provider ブロックの数は
コードで固定される。リージョンを増やすには provider ブロックを足す。

## 構成図

![東京から大阪への S3 クロスリージョンレプリケーションの構成図](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: 東京用(デフォルト)と大阪用(`alias = "secondary"`)の
  2 つの AWS provider を定義する。
- `locals.tf`: 2 つの provider で共通に使う `default_tags` の値を定義する。
- `variables.tf`: 元と先のリージョンの variable を定義する。
- `s3.tf`: 元と先のバケット、バージョニング、レプリケーション設定を定義する。
- `iam.tf`: レプリケーション用の IAM ロールと、信頼ポリシー、権限ポリシーを
  定義する。
- `outputs.tf`: バケット名、リージョン、ロールの ARN を出力する。
- `diagrams/architecture.drawio`: 構成図のソース。
- `images/architecture.png`: draw.io CLI で出力した画像。直接編集しない。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを
  記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。

1. リージョンを「東京」にして S3 を開き、元になるバケットを作る。
   作成時に「バケットのバージョニング」を有効にする。
2. 同じ手順で、リージョンを「大阪」にした先のバケットを作る。
   こちらもバージョニングを有効にする。
3. 元のバケットを開き、「管理」タブの「レプリケーションルール」で
   ルールの作成を選ぶ。
4. ルール名を入力し、ステータスは有効のままにする。
5. 対象として、バケット内のすべてのオブジェクトに適用する選択肢を選ぶ。
6. 送信先として、このアカウントのバケットから大阪のバケットを選ぶ。
7. IAM ロールは、新しいロールを作成する選択肢を選ぶ。
   コンソールが、元と先のバケットに合わせたポリシーを自動で作る。
8. 追加のオプションで、削除マーカーのレプリケーションを有効にする。
9. 保存する。既存オブジェクトを複製するかを尋ねられた場合は、
   バケットが空のため不要である。

Terraform では、7 でコンソールが自動で作る IAM ロールを `iam.tf` に自分で書く。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `plan` で、東京と大阪の両方のリソースが 1 回の実行に含まれることを
  確認する。どちらのリージョンに作るかは `provider` の指定で決まる。

リージョンを変える場合は variable で指定する。

```bash
terraform apply -var secondary_region=ap-northeast-2
```

## 確認

元のバケットにファイルを置き、先のバケットに現れることを確認する。

```bash
SRC=$(terraform output -raw source_bucket_name)
DST=$(terraform output -raw destination_bucket_name)

echo "hello from tokyo" > hello.txt
aws s3 cp hello.txt "s3://${SRC}/hello.txt"

# レプリケーションは非同期のため、少し待ってから確認する。
aws s3 ls "s3://${DST}/"
aws s3api head-object --bucket "${SRC}" --key hello.txt \
  --query ReplicationStatus
aws s3api head-object --bucket "${DST}" --key hello.txt \
  --query ReplicationStatus
```

- 元のオブジェクトの `ReplicationStatus` は、`PENDING` から `COMPLETED` に
  変わる。
- 先のオブジェクトの `ReplicationStatus` は `REPLICA` になる。
- 先のバケットが大阪にあることを確認する。

```bash
aws s3api get-bucket-location --bucket "${DST}"
```

削除の挙動も確認する。

```bash
aws s3 rm "s3://${SRC}/hello.txt"
aws s3api list-object-versions --bucket "${DST}" --prefix hello.txt
```

- バージョン ID を指定しない削除は、削除マーカーを作る。
  `delete_marker_replication` が有効なため、先にも削除マーカーが現れる。
- バージョン ID を指定した削除は、先には複製されない。
  誤操作や悪意のある削除からデータを守るための仕様である。

## 片付け

```bash
terraform destroy
```

- バケットは `force_destroy = true` のため、オブジェクトと旧バージョンが
  残っていても削除される。

## コスト

- S3: 保存しているデータ量とリクエスト数に応じて課金される。
  バージョニングが有効なため、旧バージョンと先のバケットの複製も
  保存量に含まれる。
- S3 レプリケーション: 複製のリクエストと、リージョン間のデータ転送に
  課金される。数個の小さなファイルであればごくわずかである。
- IAM ロール: 無料である。

確認が終わったらその日のうちに `destroy` する。
