# 01_s3_basics: S3 バケットに基本の設定を付ける

## 何の練習か

`00_init` のバケットに、実務でほぼ必ず付ける 3 つの設定を足す。
あわせて、値を 1 か所にまとめて使い回す書き方を知る。

- variable で入力を受け取り、locals で値を組み立て、output で結果を出す。
- provider の `default_tags` で、すべてのリソースに共通のタグを付ける。
- `aws_s3_bucket.this.id` のように、ほかのリソースの属性を参照する。
- 参照から作成順序が自動で決まることを知る。

## 作るもの

- S3 バケット 1 つ(東京リージョン)
- バージョニングの設定(有効)
- デフォルト暗号化の設定(SSE-S3)
- パブリックアクセスブロックの設定(4 項目すべて有効)

このうち `00_init` のバケットと実際に挙動が変わるのは、バージョニングだけである。
暗号化とパブリックアクセスブロックは、新しいバケットでは既定で有効になっている。

- 暗号化の既定は SSE-S3(S3 が管理する鍵)である。
  - KMS の AWS マネージドキー(`aws/s3`)を使う SSE-KMS とは別の方式である。
- パブリックアクセスブロックの既定は、4 項目すべて有効である。

既定値と同じ設定をあえてコードに書く理由は、次の 3 つである。

- その設定にすると決めたことが、コードから分かる。
- 誰かがコンソールで設定を変えても、`plan` の差分で気付いて元に戻せる。
- AWS 側の既定値が将来変わっても、影響を受けない。

S3 では、バケット本体と各設定が別々のリソースになっている。
設定側のリソースが `bucket` にバケットの ID を受け取ることで結び付く。

バケット名の prefix は `practice-terraform-01-` である。
演習用のため `force_destroy = true` とし、中身があっても `destroy` で消せる。

## 構成図

![S3 バケットに 3 つの基本設定を付ける構成](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `providers.tf`: AWS provider のリージョンと `default_tags` を定義する。
- `variables.tf`: 入力値(リージョン、プロジェクト名)を定義する。
- `locals.tf`: 演習名、バケット名の prefix、共通タグを定義する。
- `main.tf`: S3 バケットと、その 3 つの設定のリソースを定義する。
- `outputs.tf`: バケットの名前、ARN、付いたタグを出力する。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
- `diagrams/architecture.drawio`: 構成図のソース。
- `images/architecture.png`: draw.io CLI で出力した画像。直接編集しない。

## AWS コンソールでの設定手順

同じものをコンソールで作る場合の手順である。

1. AWS マネジメントコンソールにサインインし、リージョンを「東京」にする。
2. サービス検索で「S3」を開き、バケットの作成画面を開く。
3. バケット名に一意な名前を入力する(例: `practice-terraform-01-<任意の文字列>`)。
4. パブリックアクセスのブロック設定で、「すべてブロック」が有効なことを確認する。
5. バケットのバージョニングを「有効」にする。
6. タグに `Project` = `practice-terraform` を追加する。
7. タグに `Exercise` = `01_s3_basics` を追加する。
8. デフォルトの暗号化で、S3 マネージドキーによる暗号化(SSE-S3)を選ぶ。
9. バケットを作成する。
10. 作成したバケットを開き、「プロパティ」タブでバージョニング、タグ、暗号化を確認する。
11. 「アクセス許可」タブでパブリックアクセスのブロック設定を確認する。

コンソールでは 1 画面で済むが、Terraform では 4 つのリソースに分かれる。

片付けるときは、バケットを空にしてから削除する。
バージョニングが有効なため、旧バージョンと削除マーカーも消す必要がある。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。

```bash
terraform init
terraform plan
terraform apply
```

- `plan` で `4 to add` になることを確認する。
- `plan` の出力で、バケットの `tags_all` に `default_tags` の値が入ることを見る。
- 設定側の `bucket` が `(known after apply)` になっていることを見る。
  - バケット名は作成後に決まるため、参照先の値は `apply` まで分からない。

variable の値は `-var` で上書きできる。次の `plan` で prefix とタグが変わる。

```bash
terraform plan -var project=my-practice
```

バケット名が変わるため、`apply` 済みの状態ではバケットが作り直しになる。
ここでは `plan` の表示を見るだけにし、`apply` はしない。

## 確認

```bash
terraform output
terraform state list
```

- `output` にバケットの名前、ARN、タグが表示される。
- `state list` にリソースが 4 つ表示される。

AWS CLI で実際の設定を確認する。

```bash
BUCKET=$(terraform output -raw bucket_name)
aws s3api get-bucket-versioning --bucket "$BUCKET"
aws s3api get-bucket-encryption --bucket "$BUCKET"
aws s3api get-public-access-block --bucket "$BUCKET"
aws s3api get-bucket-tagging --bucket "$BUCKET"
```

- バージョニングの `Status` が `Enabled` である。
- 暗号化の `SSEAlgorithm` が `AES256` である。
- パブリックアクセスブロックの 4 項目がすべて `true` である。
- タグに `Project` と `Exercise` がある。

依存関係は次のコマンドで確認できる。3 つの設定がバケットに依存している。

```bash
terraform graph
```

## 片付け

```bash
terraform destroy
```

`force_destroy = true` のため、オブジェクトを入れていてもバケットごと削除される。

## コスト

空のバケットと、ここで付けた設定に料金はかからない。
オブジェクトを入れた場合は、保存量とリクエスト数に応じて課金される。
バージョニングが有効なため、旧バージョンも保存量に含まれる。
