---
name: orchestrate
description: 司令塔として作業をサブタスクに分け、依存の順に Editor の Thread へ spawn し、各 Thread が agflo ship で出した PR を監視して、approve されたものを merge しながら次のサブタスクへ進める。サブタスクは会話から切り出すほか、issue の並びや umbrella issue の sub-issue から作れる。/orchestrate と頼まれたときに使う。Editor のターミナルの外 (EDITOR_TERMINAL_ID が無い環境) では使えない。
disable-model-invocation: true
---
# orchestrate

サブタスクごとに Thread を spawn して実装と PR の作成を任せ、PR が merge されたら、それで依存が解けたサブタスクを次に spawn する。
自分は実装もレビューもしない。
するのは、サブタスクへの分割、spawn、PR の監視、approve 済みの PR の merge、ユーザーへの報告である。

サブタスクの完了は、それを任せた Thread のブランチの PR が merge されたことで判定する。
merge したのが自分でも人間でも同じに扱う。
approve まで進まない PR は人間が Thread で面倒を見るので、待つだけで手を出さない。

## 1. サブタスクと依存を決める

引数と会話から、サブタスクの出どころを決める。

- 会話や引数で示された作業: 1 つの PR で完結する単位に分ける
- issue の番号の並び: issue 1 つを 1 つのサブタスクにする
- umbrella issue の番号: その open な sub-issue を 1 つずつサブタスクにする

会話から切り出すサブタスクの依存は、作業の中身から決める。
後のサブタスクが前のサブタスクの変更の上でしか作れないなら、前のものに依存させる。

issue から作るときは、sub-issue と各 issue の依存 (blocked by) を GraphQL で取る。

```sh
gh api graphql -f query='query($owner:String!,$repo:String!,$number:Int!){repository(owner:$owner,name:$repo){issue(number:$number){title state subIssues(first:50){nodes{number title state}} blockedBy(first:20){nodes{number state}}}}}' \
  -f owner=<owner> -f repo=<repo> -F number=<番号>
```

issue の依存は次の順に決める。

1. blocked by が張られていれば、それに従う
2. 張られていない umbrella issue の sub-issue は、本文に「sub-issue の順に進める」のような指示があれば、一覧の順に 1 つずつ進める
3. どちらも無ければ、依存は無いものとする

対象の外の open な issue に blocked されている issue は、その issue が close されるまで spawn しない。

## 2. 計画を確かめる

次をユーザーに示し、一度の承認を得てから始める。

- サブタスクの一覧と、それぞれの依存と spawn する順
- 同時に動かす Thread の数の上限 (既定 3)
- approve 済みの PR を自分が merge すること
- issue から作ったサブタスクで、merge 後も issue が open のまま残ったら、PR へのリンクをコメントして close すること

依存が無くても、同じファイルを触りそうなサブタスクは同時に動かさず、順に並べる。
作業の中身から判断し、根拠を計画に添える。

承認の後は、計画どおりに進む限りユーザーに確かめない。

## 3. spawn する

依存がすべて片付き、動いている Thread が上限より少ないあいだ、次のサブタスクを spawn する。
spawn は spawn-claude の手順に従う。
ユーザーがエージェントを指定したときだけ、spawn-codex か spawn-agy を使う。

spawn-* の手順と違うのは次の 2 点である。

- `--base` は付けない。依存先の変更は merge 済みなので、origin の既定ブランチから分岐すれば入っている
- プロンプトの終わりの条件を次にする
  - 実装して検証し、commit する
  - そのあと agflo-ship skill で PR を作り、CI と bot のレビューへの対応まで進める
  - ship の意図には、サブタスクの目的 (issue から作ったなら issue の URL) と、PR を 1 つにまとめて stack に分けないことを書く
  - merge はしない

spawn が出す `branch:` を、サブタスクと組で控える。
ブランチ名は `--name` から組み立てず、この出力を使う。
spawn が失敗したら、同じコマンドを繰り返さずにユーザーに伝えて止まる。

## 4. 監視する

控えたブランチのうち、まだ merge も close もされていないものを監視する。
監視には次のコマンドを使う。
`set --` の後に、監視するブランチを並べる。

```sh
set -- <branch> <branch> ...
export default_branch=$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name)
timeout=540
deadline=$(( $(date +%s) + timeout ))
while :; do
  events=$(for branch in "$@"; do
    gh pr list --head "$branch" --state all --limit 1 \
      --json number,state,baseRefName,mergeStateStatus,latestReviews \
      --jq '.[] | [.latestReviews[].state] as $reviews
        | (if .state == "MERGED" then "merged"
           elif .state == "CLOSED" then "closed"
           elif .baseRefName == $ENV.default_branch
             and ($reviews | index("APPROVED")) and ($reviews | index("CHANGES_REQUESTED") | not)
             and .mergeStateStatus == "CLEAN" then "mergeable"
           else empty end) as $event
        | "\($event) \(.number)"' |
      while read -r event pr; do echo "$event $branch $pr"; done
  done)
  [ -n "$events" ] && { printf '%s\n' "$events"; break; }
  [ "$(date +%s)" -ge "$deadline" ] && break
  sleep 60
done
```

- バックグラウンドのコマンドの出力を待つ機能があれば、それで動かす (Claude Code なら Monitor)。そのときは `timeout` を伸ばしてよい
- 無ければ、フォアグラウンドで実行する。何も出ずに終わったら、同じコマンドを実行し直す
- 監視するブランチが変わったら、コマンドを起動し直す

コマンドは、どれかのブランチに次の変化が見つかると `<行の種類> <branch> <PR 番号>` を出して終わる。

| 行 | 条件 | すること |
| --- | --- | --- |
| `mergeable` | base が既定ブランチで、approve があり、changes requested が無く、merge できる状態 (`CLEAN`) | 「5. merge する」 |
| `merged` | merge された | 「6. 次へ進む」 |
| `closed` | merge されずに close された | ユーザーに伝える。そのサブタスクに依存するものは spawn せず、ほかは進める |

ship が意図に反して stack に分けると、PR の base が既定ブランチでなくなり、`mergeable` は出ない。
その場合は人間が Thread で扱う。

## 5. merge する

`gh pr view <PR 番号> --json state,baseRefName,mergeStateStatus,latestReviews` で状態を確かめ直してから merge する。

```sh
gh pr merge <PR 番号> --squash
```

repository が squash を許していなければ、`gh repo view --json squashMergeAllowed,mergeCommitAllowed,rebaseMergeAllowed` で許されている方式を選ぶ。
ブランチは消さない (`--delete-branch` を付けない)。worktree が使っているので、ローカルのブランチは消せない。

merge に失敗したら、理由をユーザーに伝え、そのブランチを監視から外す。
外さないと、同じ `mergeable` が出続ける。

## 6. 次へ進む

`merged` を受けたら、そのブランチを base にした open な PR が残っていないかを `gh pr list --base <branch> --state open` で確かめる。
残っていれば、ship が stack に分けた上の層なので、完了とせずにユーザーに伝え、そのサブタスクに依存するものは spawn しない。

残っていなければ、そのサブタスクを完了とする。
issue から作ったサブタスクで issue が open のままなら、PR へのリンクをコメントして close する。
PR の本文に `Closes #<番号>` が入るとは限らない。

そのあと「3. spawn する」に戻る。
サブタスクがすべて片付き、監視するブランチが無くなったら終える。

## 7. 報告する

次のときだけユーザーに伝える。
途中の経過は逐一報告しない。

- spawn したとき: サブタスク、Thread の名前、ブランチ
- merge したとき、`closed` を受けたとき、merge に失敗したとき、stack が残ったとき
- 終えたとき: サブタスクごとの PR と結果の一覧、止めたサブタスクとその理由

## セッションを開き直したとき

控えたブランチの一覧は会話にしか残らない。
開き直したら、ユーザーにサブタスクとブランチの組を聞いて組み立て直す。
issue から作ったサブタスクは、issue の状態と `gh pr list --state all --search "<issue の番号>"` などから組み立てられることがある。

## ユーザーからの追加 context

$ARGUMENTS
