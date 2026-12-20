# CLAUDE.md

## コミットメッセージ

- [Conventional Commits](https://www.conventionalcommits.org/) に従う。
  形式は `<type>[(scope)]: <description>`。
  - type は `feat` / `fix` / `docs` / `chore` / `refactor` / `test` / `ci` などから選ぶ。
  - 例: `feat: add vpc module`、`chore: add CODEOWNERS`
- title(1 行目)のみを書く。body は書かない。
- footer も書かない。`Refs: #1` や `Closes #1` などの reference、
  `Co-Authored-By` などの trailer を含めない。

## 著者記述

- コミットメッセージ、PR 本文、issue、コメントに AI ツールの著者記述を入れない。
  - 例: `Co-Authored-By: Claude ...`、`🤖 Generated with Claude Code`

## Pull Request

- main へは PR 経由でのみ反映する。マージ方法は rebase のみ(コミット単位を維持する)。
- PR 内の各コミットがそのまま main の履歴になるため、意味のある単位でコミットし、すべてのコミットを上記の形式にする。
- PR タイトルも Conventional Commits の形式にする。

## Terraform

- コードは `aws/<練習内容>/*.tf` に置く。各ディレクトリは独立したルートモジュールとする。
- Terraform 公式の標準構成に従う。
  - [Style Guide](https://developer.hashicorp.com/terraform/language/style)
  - [Standard Module Structure](https://developer.hashicorp.com/terraform/language/modules/develop/structure)
- ファイル分割は次を基本とする。不要なファイルは作らない。
  - `terraform.tf` / `backend.tf` / `providers.tf`
  - `main.tf` / `variables.tf` / `outputs.tf` / `locals.tf`
- `main.tf` が大きくなったら `network.tf`、`storage.tf`、`compute.tf` のように用途別に分割する。
- variable と output はアルファベット順に並べる。
- `.tf` を変更したら `terraform fmt` と `terraform validate` を通してから完了とする。
- リージョンは `ap-northeast-1` を基本とする。
- `required_version` は `>= 1.10`、AWS provider は `~> 6.0` とする。
- `.terraform.lock.hcl` はコミットする。
- S3 バケットなど一意な名前が必要なリソースは `bucket_prefix` などの prefix 指定を使う。
  - prefix は `practice-terraform-<番号>-` とする。
- `default_tags` に `Project = "practice-terraform"` と `Exercise = "<ディレクトリ名>"` を付ける。
  - `00_init` は最小構成を保つため対象外とする。
- `terraform apply` と `terraform destroy` は、ユーザーの明示的な指示がない限り実行しない。

### 演習ディレクトリの README

- 各 `aws/<練習内容>/` の直下に `README.md` を置く。見本は `aws/00_init/README.md` とする。
- 見出しは次の順にする。
  - `# <ディレクトリ名>: <ひとことで何を作るか>`
  - `## 何の練習か`
  - `## 作るもの`
  - `## 構成図`
  - `## ファイル構成`
  - `## AWS コンソールでの設定手順`
  - `## Terraform での実行手順`
  - `## 確認`
  - `## 片付け`
  - `## コスト`
- 「ファイル構成」には、ディレクトリ内の各ファイルが何を定義しているかを 1 つずつ書く。
  - 自動生成される `.terraform.lock.hcl` も含める。
- 「構成図」には `images/architecture.png` を埋め込む。
  - ソースは `diagrams/architecture.drawio` とし、`aws-architecture-diagram` スキルで作る。
  - PNG は draw.io CLI で出力する。PNG を直接編集しない。
  - `.tf` の構成を変えたら構成図も更新する。
- 「AWS コンソールでの設定手順」には、同じ構成をコンソールで手作業する場合の手順を番号付きで書く。
