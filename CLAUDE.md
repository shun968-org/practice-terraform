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
