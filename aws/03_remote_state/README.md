# 03_remote_state: state を S3 backend に移行する

## 何の練習か

これまでローカルの `terraform.tfstate` に置いていた state を、S3 に移す。

- `backend.tf` に backend の設定を書く。
- `terraform init -migrate-state` で、ローカルの state を S3 にコピーする。
- `-backend-config` で、backend の設定の一部を `init` のときに渡す。
- `use_lockfile` による state のロックを確認する。

state を S3 に置くと、複数人や CI から同じ state を使える。
ロックは、2 つの操作が同時に state を書き換えて壊すのを防ぐ。

## 作るもの

- state を保存する S3 バケット 1 つ(東京リージョン)
- バージョニングの設定(有効)
- デフォルト暗号化の設定(SSE-S3)
- パブリックアクセスブロックの設定(4 項目すべて有効)

このモジュールは、自分の state を置くバケットを自分で作る。
バケットができるまで S3 backend は使えないため、次の順で進める。

1. backend の設定なし(ローカル state)でバケットを作る。
2. `backend.tf` のコメントを外し、state を S3 に移行する。
3. ロックの動きを確認する。
4. state をローカルに戻してから、バケットを削除する。

バケット名は `bucket_prefix` で自動生成するため、`apply` するまで決まらない。
また、backend ブロックでは variable やリソースの参照を使えない。
そのため `bucket` は `backend.tf` に書かず、`init` のときに引数で渡す。
この方法を partial configuration と呼ぶ。

ロックには S3 だけで完結する `use_lockfile` を使う。
操作中だけ、state と同じ場所に `<key>.tflock` というオブジェクトが置かれる。

バケット名の prefix は `practice-terraform-03-` である。

## 構成図

![ローカルの state を S3 バケットへ移行し、ロックを置く流れ](images/architecture.png)

## ファイル構成

- `terraform.tf`: Terraform 本体と AWS provider のバージョン制約を定義する。
- `backend.tf`: S3 backend の設定を定義する。最初はコメントアウトしてある。
- `providers.tf`: AWS provider のリージョンと `default_tags` を定義する。
- `main.tf`: state 用の S3 バケットと、その 3 つの設定を定義する。
- `outputs.tf`: state 用バケットの名前を出力する。
- `.terraform.lock.hcl`: `init` が選んだ provider のバージョンとハッシュを記録する。
  - 自動生成されるファイルで、手では編集しない。コミットする。
  - state のロック(`.tflock`)とは別のものである。
- `diagrams/architecture.drawio`: 構成図のソース。
- `images/architecture.png`: draw.io CLI で出力した画像。直接編集しない。

## AWS コンソールでの設定手順

この節は Terraform との違いを比べるための参考であり、演習では実行しない。
演習では、バケットも次の節の `terraform apply` が作る。

コンソールで作れるのは state 用のバケットまでである。
backend の設定と state の移行は Terraform 側の操作で、コンソールに対応する画面はない。

1. AWS マネジメントコンソールにサインインし、リージョンを「東京」にする。
2. S3 でバケットの作成画面を開く。
3. バケット名に一意な名前を入力する(例: `practice-terraform-03-<任意の文字列>`)。
4. パブリックアクセスのブロック設定で、「すべてブロック」が有効なことを確認する。
5. バケットのバージョニングを「有効」にする。
6. デフォルトの暗号化で、S3 マネージドキーによる暗号化(SSE-S3)を選ぶ。
7. バケットを作成する。

実務では、state 用のバケットだけを先に手作業や別のモジュールで作ることも多い。
その場合は、バケット名を `backend.tf` に直接書ける。

## Terraform での実行手順

AWS の認証情報を設定したうえで、このディレクトリで実行する。
state のオブジェクトを読み書きするため、S3 のオブジェクト操作の権限も必要である。

すべて Terraform のコマンドで進める。コンソールでの手作業はない。
state を手でアップロードする操作もなく、`init -migrate-state` がコピーする。

- 手順 1: `terraform apply` がバケットを作る。state はまだ PC にある。
- 手順 2: `backend.tf` のコメントを外して `init` し直す。state が S3 に移る。
- 確認: state が S3 にあることと、ロックの動きを見る。
- 手順 3: `backend.tf` をコメントに戻して `init` し直す。state が PC に戻る。
- 片付け: `terraform destroy` でバケットを消す。

### 1. ローカル state でバケットを作る

```bash
terraform init
terraform apply
ls terraform.tfstate
```

この時点では、state はローカルの `terraform.tfstate` にある。

### 2. state を S3 に移行する

バケット名をシェル変数に入れておく。

```bash
BUCKET=$(terraform output -raw state_bucket_name)
echo "$BUCKET"
```

`backend.tf` を開き、`terraform { ... }` ブロックの行頭の `#` を外す。
説明のコメントはそのままでよい。外したあとは次の形になる。

```hcl
terraform {
  backend "s3" {
    key          = "03_remote_state/terraform.tfstate"
    region       = "ap-northeast-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

backend を変えたあとは `init` のやり直しが必要である。
`-migrate-state` を付けると、いまの state を新しい backend にコピーする。

```bash
terraform init -migrate-state -backend-config="bucket=$BUCKET"
```

既存の state を新しい backend にコピーするかを聞かれるので、`yes` と答える。

`-backend-config` を付け忘れると、最初に `bucket` の入力を求められる。
これはバケット名の入力であり、`yes` と答える質問ではない。
誤って入力したときは、何も変更されていないので、正しい引数でやり直す。

`backend.tf` のコメントを外したあとは、`init` が済むまで `terraform output` を使えない。
`BUCKET` を入れ直すときは、ローカルの state から読む。

```bash
BUCKET=$(grep -o 'practice-terraform-03-[0-9a-z]*' terraform.tfstate | head -1)
```

### 3. ローカルに戻す

「確認」の内容を見終わったら、`destroy` の前に state をローカルに戻す。
`backend.tf` の `terraform { ... }` ブロックを、再び `#` でコメントアウトする。

```bash
terraform init -migrate-state
```

state をローカルにコピーするかを聞かれるので、`yes` と答える。

```bash
terraform state list
```

リソースが 4 つ表示されれば、state はローカルに戻っている。

## 確認

手順 2 のあと、手順 3 の前に行う。

### state が S3 にあること

```bash
aws s3 ls "s3://$BUCKET/03_remote_state/"
terraform state list
```

- `terraform.tfstate` というオブジェクトがある。
- `state list` にリソースが 4 つ表示される。S3 の state を読んだ結果である。
- ローカルの `terraform.tfstate` は、もう使われていない。
- `.terraform/terraform.tfstate` に、backend の設定(バケット名など)が記録されている。

バージョニングが有効なため、state を書き換えるたびに旧バージョンが残る。

```bash
aws s3api list-object-versions --bucket "$BUCKET" \
  --prefix 03_remote_state/ --query 'Versions[].[Key,VersionId,IsLatest]'
```

### ロックの動き

ターミナルを 2 つ使う。
1 つ目で、確認の入力待ちで止まる操作を実行する。
ここではパブリックアクセスブロックの作り直しを指示する。

```bash
terraform apply -replace=aws_s3_bucket_public_access_block.state
```

`Enter a value:` で止まったら、何も入力せずにそのままにする。
この間、1 つ目のターミナルがロックを持っている。

2 つ目のターミナルで、同じディレクトリから次を実行する。

```bash
terraform plan
```

- `Error acquiring the state lock` と表示されて失敗する。
  - エラーには、ロックを持っている操作の ID、実行者、時刻が表示される。

続けて 2 つ目のターミナルで、ロックの実体を見る。

```bash
BUCKET=$(terraform output -raw state_bucket_name)
aws s3 ls "s3://$BUCKET/03_remote_state/"
```

- `terraform.tfstate.tflock` というオブジェクトが増えている。

1 つ目のターミナルに戻り、`no` と入力して `apply` を取り消す。
もう一度 `aws s3 ls` を実行し、`.tflock` が消えていることを確認する。

操作が異常終了してロックが残った場合は、`terraform force-unlock <ロック ID>` で外す。
ほかの人が操作中でないことを確かめてから使う。

## 片付け

必ず「3. ローカルに戻す」を終えてから実行する。

```bash
terraform destroy
```

`force_destroy = true` のため、バケットに残った state のオブジェクトごと削除される。

S3 backend のまま `destroy` してはいけない。
state を置いているバケット自身を消すことになり、最後に state を保存できず失敗する。

## コスト

state は数 KB のオブジェクトで、保存量とリクエスト数に応じた料金はごくわずかである。
バージョニングにより旧バージョンも保存量に含まれるが、演習の範囲では小さい。
`destroy` すればバケットごと消え、料金は残らない。
