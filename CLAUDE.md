# CLAUDE.md

## コミットメッセージ

- [Conventional Commits](https://www.conventionalcommits.org/) に従う。形式は `<type>[(scope)]: <description>`。
  - type は `feat` / `fix` / `docs` / `chore` / `refactor` / `test` / `ci` などから選ぶ。
  - 例: `feat: add vpc module`、`chore: add CODEOWNERS`
- title(1 行目)のみを書く。body は書かない。
- footer も書かない。`Refs: #1` や `Closes #1` などの reference、`Co-Authored-By` などの trailer を含めない。

## 著者記述

- コミットメッセージ、PR 本文、issue、コメントに AI ツールの著者記述を入れない。
  - 例: `Co-Authored-By: Claude ...`、`🤖 Generated with Claude Code`

## Pull Request

- main へは PR 経由でのみ反映する。マージ方法は rebase のみ(コミット単位を維持する)。
- PR 内の各コミットがそのまま main の履歴になるため、意味のある単位でコミットし、すべてのコミットを上記の形式にする。
- PR タイトルも Conventional Commits の形式にする。
