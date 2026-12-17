# Coordinator + Workers

大きな課題、issue の並び、または会話の中で次々に出てくる複数の独立した話題をサブタスクに分け、ワーカー Thread へ `editor spawn` して分業する。

## 1. サブタスクと依存関係を整理する

依頼の形に合わせてサブタスクを切り出す。

- **会話中の連続した複数の話題**: メインの会話を止めないよう、独立した話題ごとに 1 つのサブタスクとして切り出す。同じファイルを触る話題は 1 つの Thread にまとめる。
- **大きな課題の分割**: 1 つの PR または 1 つの独立した検証単位で完結する粒度に分割する。
- **issue の番号の並び**: issue 1 つを 1 つのサブタスクにする。
- **umbrella issue の番号**: open な sub-issue を 1 つずつサブタスクにする。

後のサブタスクが前のサブタスクの変更の上にしか作れない場合は依存関係を持たせる。依存がなくても同じファイルを触りそうなサブタスクは同時に動かさず、直列の順番に並べる。

issue や umbrella issue から作るときは、本文と sub-issue を GraphQL で取得する。
`--paginate --slurp` で `subIssues` の全ページを取得し、各ページの `nodes` を取得順に結合する。

```sh
gh api graphql --paginate --slurp -f query='query($owner:String!,$repo:String!,$number:Int!,$endCursor:String){repository(owner:$owner,name:$repo){issue(number:$number){title body state repository{nameWithOwner} subIssues(first:50,after:$endCursor){nodes{number title body state repository{nameWithOwner}} pageInfo{hasNextPage endCursor}}}}}' \
  -f owner=<owner> -f repo=<repo> -F number=<番号>
```

依頼された各 issue（umbrella issue を含む）と、サブタスクにする各 open な sub-issue に対し、次のクエリを個別に実行して `blockedBy` の全ページを取得する。
`owner`、`repo`、`number` は取得対象の issue に合わせ、各ページの `nodes` を結合して依存グラフに反映する。

```sh
gh api graphql --paginate --slurp -f query='query($owner:String!,$repo:String!,$number:Int!,$endCursor:String){repository(owner:$owner,name:$repo){issue(number:$number){blockedBy(first:20,after:$endCursor){nodes{number state repository{nameWithOwner}} pageInfo{hasNextPage endCursor}}}}}' \
  -f owner=<owner> -f repo=<repo> -F number=<番号>
```

どちらの取得でもエラーや権限不足、issue の `null` 応答などで全件取得を確認できなければ、依存判定と spawn を止めてユーザーに確認する。

issue は `repository.nameWithOwner` と `number` の組で識別する。
今回のサブタスク一覧に含まれない issue を「対象外」とし、対象外の open な issue に block されているものは、それが close されるまで spawn しない。
issue の依存は次の優先順で決める。

1. `blockedBy` が張られていればそれに従う。
2. 張られていない umbrella issue の sub-issue で、本文に「一覧の順に進める」といった指示があればその順に直列化する。
3. どちらも無ければ独立とみなす。

## 2. 計画と進行方法をユーザーに確認する

spawn を始める前に次を示し、承認と進行方法の指定を受ける（単発の話題を 1 つだけ切り出す場合も、任せる範囲と完了条件が曖昧なら先に確認する）。

- サブタスクの一覧、担当エージェント、依存順と同時実行数の上限（既定 3）
- 同じファイルを触りそうなために直列化した箇所とその根拠
- 各ワーカーの完了条件（例: 実装と検証まで行い commit しない / commit まで / `agflo-ship` で PR 作成まで）
- **進行と同期の方法**（次のどちらで進めるか、またはユーザー指定の別手順か）
  - **方式 A（合図ベース）**: spawn して報告したあと待機し、ユーザーの合図を受けてから結果確認や後続サブタスクの spawn を行う。
  - **方式 B（PR 監視と自動 merge）**: 各ワーカーが `agflo-ship` で出した PR を監視し、approve 済みの PR をコーディネーターが merge しながら依存が解けた次のサブタスクを自動で spawn する（issue 由来のサブタスクで merge 後も open のまま残った issue をコメント付きで close することもあわせて確認する）。

## 3. ワーカーを spawn する

依存がすべて解消し、稼働中の Thread 数が上限未満のサブタスクを、`SKILL.md` の共通手順に従って `editor spawn` する。

- **分岐元**: 依存先の変更がすでに既定ブランチへ merge 済みなら `--base` は付けない。ローカルの未 merge ブランチの上に続けて作業させるときだけ `--base "<親ブランチ>"` を付ける。
- **方式 B（PR 監視）を選んだ場合の完了条件**: ワーカーのプロンプトの完了条件を次の内容にする。
  - 実装して検証し、commit する。
  - 続けて `agflo-ship` skill で PR を作り、CI と bot のレビュー対応まで進める。
  - ship の意図にはサブタスクの目的（issue 由来なら issue の URL）と、PR を stack に分けず 1 つにまとめることを書く。
  - merge はしない。

出力された `worktree:` と `branch:` をサブタスクと組で控え、spawn したサブタスク、担当エージェント、Thread 名、ブランチを簡潔に報告する。

## 4A. 合図ベースで進める場合（方式 A）

起動した Thread の完了は勝手にポーリングせず待機する。
ユーザーから完了の合図や確認依頼を受けたら、控えた `worktree` に対して `git -C "<worktree>" status --untracked-files=all`、`git -C "<worktree>" log`、`git -C "<worktree>" diff`、`git -C "<worktree>" diff --cached` を確認し、未追跡ファイルの内容も読んで、結果を要約する。
次の依存サブタスクを spawn する前に、先行タスクの未コミット変更が必要か確認する。
`--base` は親ブランチの HEAD commit から分岐するため、必要な未コミット変更は先に先行タスクの worktree で commit するか、一時パッチとして保存して新しい worktree に適用する。
パッチで引き継ぐ場合は、`git -C "<先行 worktree>" diff --binary HEAD -- <対象パス> > <パッチファイル>` で必要な追跡済み変更を保存し、必要な未追跡ファイルの一覧も控える。
対象に submodule がある場合は、そのパスと実際の HEAD を記録し、内部の必要な追跡済み変更を submodule 内の `git diff --binary HEAD -- <対象パス>` で別のパッチに保存する。
内部の index にだけ存在する変更も残すため、submodule 内の `git diff --cached --binary HEAD -- <対象パス>` も独立したパッチに保存する。
index 用パッチが追加・更新する各 gitlink のパスと復元後の commit も控える。
内部の必要な未追跡ファイルも別途控え、入れ子の submodule にも同じ手順を適用する。
親リポジトリのパッチに含まれる gitlink だけでは、submodule の HEAD と内部ファイルは復元されない。
spawn 時のプロンプトには、コーディネーターが引き継ぎ確認を終えて開始を指示するまで、ファイルの変更や依存サブタスクの作業をせず待機するよう明記する。
コーディネーターが `git -C "<新 worktree>" apply --check <パッチファイル>` の成功後に `git -C "<新 worktree>" apply <パッチファイル>` を実行し、控えた未追跡ファイルも相対パスを保って別途コピーする（追跡済み変更がなければパッチの保存と適用は省く）。
新規 submodule の gitlink が新 worktree の index にない場合は、パッチ内の gitlink の commit を使い、`git -C "<新 worktree>" update-index --add --cacheinfo 160000,<commit>,<対象パス>` で登録してから初期化する。
必要な submodule は新 worktree 内で `git submodule update --init -- <対象パス>` により初期化する。
初期化に失敗し、対象パスに Git リポジトリがまだなければ、先行 worktree のローカル submodule を取得元として `git clone --no-hardlinks --no-checkout "<先行 worktree>/<対象パス>" "<新 worktree>/<対象パス>"` で作成する。
初期化途中のリポジトリがある場合も含め、記録した HEAD の commit がなければ、その submodule 内で `git fetch "<先行 worktree>/<対象パス>" <記録した HEAD>` により取得する。
取得後は各 submodule 内で `git checkout --detach <記録した HEAD>` を実行し、記録した HEAD に合わせる。
index 用パッチを適用する前に、追加・更新する各 gitlink が指す入れ子の submodule も上記の手順で初期化し、その中で `git cat-file -e "<復元後の commit>^{commit}"` により object の存在を確認する。
存在しなければ、その入れ子の submodule 内で `git fetch "<先行 worktree>/<入れ子の submodule のパス>" <復元後の commit>` により取得して再確認し、取得や確認に失敗した場合は index の復元を止める。
object の存在を確認したら、index 用パッチが新規追加する gitlink のうち、初期化のために一時登録したものだけを、その gitlink を含むリポジトリ内で `git update-index --force-remove -- <対象パス>` により index から外す（submodule の作業ツリーは残す）。
各 submodule 内では、空でない index 用パッチを `git apply --cached --check <index 用パッチ>` の成功後に `git apply --cached <index 用パッチ>` で index に復元する。
作業ツリー用の空でないパッチは `git apply --check` の成功後に通常の `git apply` で適用し、必要な未追跡ファイルを相対パスと権限を保ってコピーする。
入れ子の submodule も同じ順序で復元する。
新しい worktree の `git status --untracked-files=all`、`git diff`、`git diff --cached` と未追跡ファイルの内容を確認し、先行 worktree で確認した必要な変更と照合する。
通常の `git apply` はステージ状態を再現しないため、元のステージ済み変更も未ステージの差分として確認する（初期化のために登録した新規 gitlink はステージ済みになる）。
各 submodule の実際の HEAD と内部の `git diff HEAD`、`git diff --cached HEAD`、未追跡ファイルも照合する（内部の index 用パッチはステージ状態を保って復元される）。
必要な変更が揃っていなければ開始を指示せず、上記の復元手順で不足分を反映して再照合し、揃ったことを確認してからワーカーに開始を指示する。

## 4B. PR 監視と自動 merge で進める場合（方式 B）

承認後は計画どおりに進む限り途中の確認を求めない。まだ merge も close もされていないブランチを次のコマンドで監視する（`set --` の後に監視対象ブランチを並べる）。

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

バックグラウンド出力を待つ機能があればそれで動かし、無ければフォアグラウンドで実行してタイムアウト時に再実行する。監視対象ブランチが増減したら起動し直す。

出力されたイベントごとに次の処理を行う。

- `mergeable <branch> <PR 番号>`: `gh pr view <PR 番号> --json state,baseRefName,mergeStateStatus,latestReviews` で状態を確かめ直し、`gh pr merge <PR 番号> --squash`（squash 不可のリポジトリでは許可された方式）で merge する。worktree がブランチを使用中のため `--delete-branch` は付けない。
  コマンドが成功しても、[merge queue への追加や auto-merge の有効化だけの場合がある](https://cli.github.com/manual/gh_pr_merge)ため、完了とは扱わない。
  同じブランチと PR 番号を控え、そのブランチは上記の監視コマンドから外し、`gh api graphql` で対象の `PullRequest` の `state`、`mergeQueueEntry { id }`、`autoMergeRequest { enabledAt }` を直後から 60 秒間隔で取得する。他のブランチの監視も続ける。
  `state` が `MERGED` と確認できた場合だけ、控えたブランチと PR 番号で次の `merged` の処理を行い、上層 PR の確認と依存する後続の spawn まで進める。
  `OPEN` で queue 内または auto-merge 待ちなら監視を続け、issue の close と依存する後続の spawn は行わない。
  一度取得できた `mergeQueueEntry` が `OPEN` のまま `null` になった場合は queue からの除外として扱う。queue に入る前でも `OPEN` で `mergeQueueEntry` と `autoMergeRequest` がともに `null` なら待機が解除されたものとして扱う。
  除外や待機解除はユーザーに伝え、その PR の監視を止める。自動で再投入せず、依存する後続は spawn せず他の独立タスクだけ進める。
  `CLOSED` なら同じブランチと PR 番号で次の `closed` の処理を行う。取得エラーや `PullRequest` の `null` 応答で状態を確認できない場合は完了処理をせず、監視を再試行する。
  merge に失敗したら理由をユーザーに伝え、そのブランチを監視から外す。
- `merged <branch> <PR 番号>`: `gh pr list --base "<branch>" --state open` でそのブランチを親にした stack の上層 PR が残っていないか確かめる。残っていれば完了とせずユーザーに伝え、依存する後続は spawn しない。残っていなければ完了とし、issue 由来で issue が open のままなら PR リンクをコメントして close し、「3. ワーカーを spawn する」に戻る。
- `closed <branch> <PR 番号>`: merge されずに close されたことをユーザーに伝え、依存する後続は spawn せず他の独立タスクだけ進める。

出力されたイベントをすべて処理したら、残りの監視対象ブランチと新たに spawn したブランチで監視を再開する。

## 5. 完了報告

途中の経過は逐一報告せず、spawn したとき、状態が変化したとき（merge、close、失敗、stack 残存）、および全サブタスクが完了または停止したときに、サブタスクごとの結果一覧を報告する。
