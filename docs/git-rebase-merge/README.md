# rebase マージとマージコミットの比較

GitHub の PR を「Rebase and merge」でマージしたときの処理を、マージコミットを作る方式と比べる。

## 1. 比較

| | マージコミットあり | rebase マージ |
|---|---|---|
| main に増えるコミット | PR のコミット + マージコミット 1 個 | PR のコミットを作り直したもの |
| 履歴の形 | 枝分かれして合流する | 一直線 |
| PR のコミットの SHA | 変わらない | 必ず変わる |
| PR の境目 | マージコミットで分かる | 履歴からは分からない |
| PR 全体の取り消し | `git revert -m 1 <M>` の 1 回 | コミットを 1 個ずつ revert する |
| マージ後のローカルブランチ削除 | `git branch -d` | `git branch -D` |

どちらも PR 内のコミット単位は維持される。1 個にまとめるのは squash マージだけである。

## 2. マージ前

main が `A → B` と進み、`A` から切った feature ブランチに `C`、`D` がある。

```mermaid
gitGraph
    commit id: "A"
    branch feature
    checkout feature
    commit id: "C"
    commit id: "D"
    checkout main
    commit id: "B"
```

## 3. マージコミットあり

親を 2 つ持つマージコミット `M` を作る。`C` と `D` はそのまま main の履歴に入る。

```mermaid
gitGraph
    commit id: "A"
    branch feature
    checkout feature
    commit id: "C"
    commit id: "D"
    checkout main
    commit id: "B"
    merge feature id: "M"
```

## 4. rebase マージ

`C` と `D` の差分を `B` の上に 1 個ずつ当て直し、新しいコミット `C'`、`D'` を作る。元の `C` と `D` は main に入らない。

```mermaid
gitGraph
    commit id: "A"
    branch feature
    checkout feature
    commit id: "C"
    commit id: "D"
    checkout main
    commit id: "B"
    commit id: "C'" type: HIGHLIGHT
    commit id: "D'" type: HIGHLIGHT
```

| 元のコミットと同じもの | 変わるもの |
|---|---|
| 差分の内容、コミットメッセージ、author | 親コミット、committer(マージした人と時刻)、SHA |

元の署名は引き継がれない。

ブランチが main の先頭から伸びていても、GitHub は committer を書き換えるので SHA は変わる。このリポジトリの PR #4 では `97d1075` が `d4accdd` になった。

## 5. 運用上の注意

- **ローカルブランチの削除**: SHA が変わるため Git が「マージ済み」と判定できない。`git branch -D` で消す。
- **コンフリクト**: GitHub 上では rebase マージできない。手元で `git rebase origin/main` して解消し、`git push --force-with-lease` で push し直す。
- **途中のコミット**: PR 内のコミットがすべて main に並ぶ。作業途中のコミットはマージ前にまとめ、どのコミットも [CLAUDE.md](../../CLAUDE.md) のコミットメッセージのルールに従わせる。
- **PR の特定**: 履歴に PR の境目は残らない。GitHub のコミット画面にある PR へのリンクからたどる。
