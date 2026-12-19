# rebase マージの処理と、マージコミットありの場合との比較

GitHub の PR を「Rebase and merge」でマージしたときに何が起きるかを、マージコミットを作る方式(Create a merge commit)と比べて説明する。例にはこのリポジトリの実際のコミットを使う。

## 1. 結論

| | マージコミットあり | rebase マージ |
|---|---|---|
| main に増えるコミット | PR のコミット + マージコミット 1 個 | PR のコミットを作り直したもの(マージコミットなし) |
| 履歴の形 | 枝分かれして合流する | 一直線 |
| PR のコミットの SHA | 変わらない | 必ず変わる |
| PR の境目 | マージコミットで分かる | 履歴からは分からない |
| PR 全体の取り消し | `git revert -m 1 <マージコミット>` の 1 回 | PR のコミットを 1 個ずつ revert する |

どちらも PR 内のコミット単位は維持される。1 個にまとめるのは squash マージだけである。

## 2. 例の前提

main が `A → B` と進んでいて、`A` から切ったブランチに `C`、`D` の 2 コミットがあるとする。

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

## 3. マージコミットありの場合

親を 2 つ持つマージコミット `M` を新しく作り、main の先頭にする。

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

- `C` と `D` はそのまま main の履歴に入る。SHA は変わらない。
- `M` の 1 番目の親は `B`(main 側)、2 番目の親は `D`(ブランチ側)である。
- `M` のメッセージは `Merge pull request #12 from ...` のようになり、どの PR で入ったかが履歴に残る。
- `B` と `C`・`D` が同じ箇所を触っていなければ、`M` 自体に差分はない。

## 4. rebase マージの場合

PR のコミットを、main の先頭 `B` の上に 1 個ずつ順に作り直す。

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

強調表示したコミットが、作り直された `C'` と `D'` である。元の `C` と `D` は feature ブランチに残るだけで、main の履歴には入らない。

処理の中身は次のとおりである。

1. `C` の差分(`A` から `C` への変更)を `B` に当てて、新しいコミット `C'` を作る。
2. `D` の差分(`C` から `D` への変更)を `C'` に当てて、新しいコミット `D'` を作る。
3. main の先頭を `D'` にする。

`C'` と `D'` について、元のコミットから変わるものと変わらないものは次のとおりである。

| 項目 | 元のコミットとの関係 |
|---|---|
| 差分の内容 | 同じ |
| コミットメッセージ | 同じ |
| author(書いた人、日時) | 同じ |
| committer(コミットを作った人、日時) | マージした人、マージした時刻に変わる |
| 親コミット | 変わる(`C'` の親は `A` ではなく `B`) |
| SHA | 変わる |
| 署名 | 引き継がれない |

SHA は親・committer・日時などを含めて計算されるので、どれか 1 つでも変われば別の値になる。

### GitHub の rebase マージはローカルの `git rebase` と少し違う

ローカルの `git rebase` は、ブランチがすでに main の先頭から伸びていれば何もしない。GitHub の「Rebase and merge」は、その場合でも committer を書き換えてコミットを作り直す。そのため **SHA は必ず変わる**。

このリポジトリの PR #4 と #5 は、どちらも main の先頭から切った 1 コミットのブランチだったが、SHA は変わっている。

| PR | ブランチ上の SHA | main 上の SHA | メッセージ |
|---|---|---|---|
| #4 | `97d1075` | `d4accdd` | `chore: add pull request template` |
| #5 | `7469bbf` | `8034022` | `docs: update merge method to rebase only` |

### コンフリクトがあるとき

`B` と `C`・`D` が同じ箇所を触っていてコンフリクトする場合、GitHub 上では rebase マージできない。手元で解消してから push し直す。

```bash
git switch feature
git fetch origin
git rebase origin/main        # コンフリクトを解消しながら進める
git push --force-with-lease   # ブランチの履歴を書き換えたので force push が必要
```

マージコミットありの場合は、main をブランチにマージして解消すれば force push は要らない。

## 5. 運用で効いてくる違い

### マージ後のローカルブランチの削除

rebase マージでは main に入るのが別の SHA のコミットなので、Git はローカルのブランチを「マージ済み」と判定できない。`git branch -d` は失敗するため、`-D` を使う。

```bash
git switch main
git pull --ff-only
git branch -D feature    # -d だと "not fully merged" で失敗する
```

マージコミットありの場合は `C`・`D` がそのまま main に入るので、`git branch -d` で消せる。

### PR 単位で履歴を見る

マージコミットありの場合は、`git log --first-parent main` で PR 単位の履歴(マージコミットだけの列)を見られる。

rebase マージでは、どこからどこまでが 1 つの PR なのかは履歴に残らない。GitHub のコミット画面に表示される PR へのリンクからたどる。

### 取り消し(revert)

| | マージコミットあり | rebase マージ |
|---|---|---|
| PR 全体を取り消す | `git revert -m 1 <M>` | `git revert <C'>^..<D'>`(コミットの数だけ revert コミットができる) |
| コミット 1 個だけ取り消す | `git revert <C>` | `git revert <C'>` |

### 途中のコミットの品質

rebase マージでは PR 内のコミットがすべて main に並ぶ。`git bisect` で原因を探すときに各コミットを 1 個ずつ調べられる反面、途中のコミットが壊れていると調査の邪魔になる。「typo 修正」のような作業途中のコミットは、マージ前にまとめておく。

マージコミットありの場合も途中のコミットは main の履歴に入るが、`--first-parent` で読み飛ばせる。

### 署名

rebase マージで作り直されたコミットには、元の署名が引き継がれない。署名付きコミットを必須にするルールとは併用しにくい。

## 6. 3 つのマージ方法の比較

| | マージコミットあり | rebase マージ | squash マージ |
|---|---|---|---|
| main に増えるコミット | 元のコミット + マージコミット | 元のコミットと同数 | 1 個 |
| コミット単位の維持 | される | される | されない |
| 線形の履歴 | ならない | なる | なる |
| 元の SHA | 残る | 残らない | 残らない |
| PR の境目 | 分かる | 分からない | 1 コミット = 1 PR |

「コミット単位を維持する」と「履歴を線形にする」の両方を満たすのは rebase マージだけである。

## 7. このリポジトリの設定

| 設定 | 値 |
|---|---|
| Allow merge commits | 無効 |
| Allow squash merging | 無効 |
| Allow rebase merging | 有効 |
| ルールセット `main-protection` | PR 必須、線形履歴必須、force push 禁止、削除禁止、マージ方法は rebase のみ |
| Automatically delete head branches | 有効(マージ後、リモートのブランチは自動で消える) |

PR 内のコミットがそのまま main の履歴になるので、すべてのコミットメッセージを Conventional Commits の形式にする。ルールは [CLAUDE.md](../../CLAUDE.md) に書いてある。
