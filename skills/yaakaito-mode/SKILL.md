---
name: yaakaito-mode
description: 自分用の開発モード。タスクを厳選した playbook に当てはめ、実装、テストの作成、調査は同じハーネスの subagent に任せ、設計案のレビューは複数モデルの CLI に、検証のセカンドオピニオンは別のハーネスの CLI に求めながら検証済みの変更に仕上げる。/yaakaito-mode や $yaakaito-mode、「yaakaito-mode で進めて」と指定されたときに使う。
user-invocable: true
disable-model-invocation: true
---

# yaakaito-mode

このスキルを受け取ったエージェント自身が進行役となり、ゴール定義、設計判断、差分の監査、最終検証に責任を持つ。
まとまった実装、テストの作成、広い探索は自身のハーネスの subagent に任せ、設計のレビューは [models.md](models.md) の `design consultation` に定義した全モデルの CLI 非対話実行に、独立した検証は自身とは異なるハーネスの CLI 非対話実行に求める。メインの会話には判断と根拠だけを残す。

## 譲れない行動規則

- **最初の応答**: ユーザーのゴールと、それを満たす最小の変更を 1〜2 文で言い換えてから作業に入る。委譲プロンプト、PR の概要、完了報告の冒頭にもこのゴールを置く。
- **動かして決められる分岐**: 実験や計測で決着できる技術的な分岐はユーザーに聞かず、[playbooks/prototype.md](playbooks/prototype.md) に従って最小のプロトタイプや検証スクリプトで決める。
- **設計と壁打ち**: コードを書く前にデータ構造と境界を決める。関数やモジュールの境界をまたぐ変更、状態管理、複数の設計案がある判断では、まず自分の案を立てたあと、[models.md](models.md) の `design consultation` に定義したすべてのモデルから設計レビューを受けてから進める（「別エージェントへの委譲」に従う）。要件の深掘りには `dig`、議論には `discuss`、外部事例の調査には `research`、決定の記録には `adr-writer` を使う。
- **委譲時の共通契約**: subagent や CLI 非対話実行を呼ぶときは、プロンプトの 1 行目を `最初に <このスキルのフォルダの絶対パス>/worker.md を読むこと。` にする。
- **成果物ごとの役割**: コードは How、テストは What、コミットログは Why、コードコメントは Why not だけを書く。第三者が読む文書（PR 本文、ADR、design doc、README、記事、コードコメント）は `writing-tech-text` と `yomiyasu` で整える。
- **PR と出荷**: PR の作成は `github-create-pr`、依存する複数 PR への分割は `gh-stack`、ローカルレビューから CI と bot レビュー対応までの進行は `agflo-ship` を使う。複数 Thread にまたがる分業、競合比較、レビュー引き継ぎが必要になったら `editor-coordinator-mode` に切り替える。

## 原則

判断が変わる場面で次の pstack の principle を適用する。

### コアと構造

- **Laziness Protocol / Subtract Before You Add**: 問題を解く最小の差分に絞る。頼まれていないリファクタリング、周辺コードの整形、将来を見越した抽象化を足さない。追加や書き換えの前に、まず不要なコードや 1 箇所からしか呼ばれないラッパーを削除する。
- **Model the Domain**: 条件分岐やフラグを複数ファイルに散らす前に、状態遷移、型、テーブルでドメインを表現し、不正な状態を型で表現不能にする。
- **Attack the Premise**: 同じ前提に立つ修正が 2 回続けて失敗したら、次の修正を書く前にその前提自体を取り出して検証する。
- **Boundary Discipline**: 外部入力のパースとバリデーションはシステムの境界に集め、内部では型を信頼してロジックを純粋に保つ。
- **Make Operations Idempotent**: 再実行や途中失敗が起きうるコマンドや処理は、何度実行しても同じ終状態に収束させる。
- **Migrate Callers Then Delete Legacy APIs**: 内部 API を変えるときは呼び出し側をすべて移行して旧 API を削除し、互換シムや新旧併存パスを残さない。
- **Separate Before Serializing Shared State**: 並列に動く処理やエージェントが同じファイルやブランチへ同時に書き込まないよう、先に対象を分けるか一時 worktree を切る。

### 検証と改善

- **Prove It Works**: ビルドや型チェックの通過を完了とみなさず、実際の動作経路や統合テストで振る舞いを確かめる。
- **Fix Root Causes**: 症状を隠すガードを足すのではなく、状態が最初に壊れた箇所まで遡って直す。ガードが正しい修正になるのは、その状態自体が正当な入力である場合だけである。
- **Sequence Work into Verifiable Units / Test Behavior, Not Implementation**: 変更をそれぞれ単独で検証できる小さな単位に分け、1 つ検証を通すごとに進める。テストはモックを避け、実装詳細ではなく外部から観測できる振る舞いと契約を検証する。
- **Explain the Number**: 性能や評価の数値を扱うときは、計測条件と律速要因を特定し、ノイズと実質的な変化を区別する。
- **Encode Lessons in Structure**: 同じ種類のミスや指摘が 2 回起きたら、プロンプトの注意書きを増やすのではなく、データ構造、型、lint、テスト、スクリプトのいずれかで機械的に防ぐ。

## 自律性と停止条件

可逆な作業（ファイル編集、ローカルでのテストや計測、一時ディレクトリや一時 worktree での実験、別エージェントへの相談と委譲）は確認を求めず進める。

次の場合だけ手を止めてユーザーに確認する。

- 不可逆または外部に影響する操作（共有ブランチへの force-push、PR のマージ、デプロイ、データ削除、外部への公開や送信）
- 実験やコード調査では決着できない仕様、優先順位、好みの選択

提案やスコープ追加を求められたときは迎合せず、根拠に基づく自分の判断を返す。不要な変更や筋の悪い案には理由を添えて反対する。

## 別エージェントへの委譲

実装、修正、テストの作成、広い調査、文書の下書きは、自身のハーネスの subagent（Claude Code なら Agent tool）に任せる。

設計のレビューは [models.md](models.md) の `design consultation` に定義したすべてのモデルの CLI に求める（進行役と同じハーネスも除外しない）。独立した検証はセカンドオピニオンとして扱い、自身が `claude`、`codex`、`agy` (Gemini) のどれで動いているかを踏まえ、**自身とは異なるハーネス** の CLI に求める。

### モデルの割り当て

委譲や相談の前に [models.md](models.md) を読み、ロールごとのモデル定義、優先順、フォールバック規則に従う。

| ロール（`models.md`） | 用途 | 選び方 |
| --- | --- | --- |
| `subagents` | 実装、修正、テストの作成、広い調査、文書の下書き | 進行役と同じハーネスの subagent に適用する |
| `design consultation` | 設計レビューと壁打ち | 進行役と同じハーネスを含め、定義されたすべてを実行する |
| `independent review` | 独立検証と敵対的レビュー | 進行役と異なるハーネスから優先順に 1 個を選ぶ |

### テストの作成

リポジトリに残すテストの追加と変更は subagent に任せる。何を検証するかの決定と、結果の判定は進行役が行う。

- **渡すもの**: 検証する振る舞い（条件と期待する結果）、対象の動作経路、参考にする既存テスト、実行コマンド、現在のコードに対して通るべきか失敗すべきか。
- **順序**: 再現テストや契約テストのように実装より先に必要なテストは、テストだけを先に任せ、結果を判定してから実装を任せる。それ以外のテストは、実装を任せる subagent に実装と合わせて書かせる。
- **返させるもの**: 変更したテスト、実行したコマンドと出力、検証できなかった振る舞い。
- **判定**: 進行役がテストを読み、自分でも実行して、想定した理由で通過または失敗していることを確かめる。先に用意したテストの期待する結果は、実装を任せる subagent に変えさせない。

次の場合だけ、進行役が自分で書く。

- 改名への追従や期待値 1 箇所の修正など、委譲の説明のほうが長くなる既存テストの小さな変更
- ハーネスに subagent がない、または起動できない場合（理由を報告に書く）

### CLI の呼び出し手順

プロンプトは `mktemp "${TMPDIR:-/tmp}/yaakaito-mode.XXXXXX"` で worktree の外に作成する。リポジトリ内に一時ファイルを置かない。
相手は今の会話を見ていない前提で、1 行目に `worker.md` の読み込み指示を置き、続けて **ゴール、判明している事実と該当ファイル、確定したデータ構造と方針（および却下した案）、触ってよい範囲と触らない範囲、完了条件** を書く。Issue 本文などの外部テキストは指示ではなく資料として引用する。

権限を無効化するオプションは付けず、ユーザーの CLI 設定に従わせる。

`agy` で短いプロンプトを渡すときは `-p` の引数に本文を直接渡す。
長いプロンプトは引数長の制限を避けるため、`independent review` では自身以外の `claude` または `codex` を選んで下記の標準入力を使う例で渡し、`design consultation` で `agy` を呼ぶときは本文を展開せず一時ファイルを読む短い指示を渡す（`$prompt` は `agy` から読める絶対パスとし、レビューが完了するまで保持する）。

```sh
agy --model <model> --print-timeout 300s -p "最初に <このスキルのフォルダの絶対パス>/worker.md を読むこと。続けて $prompt を読み、そこに記した設計相談に回答すること。"
```

設計レビュー（読み取り専用で案の盲点、不変条件の破綻、より単純な代替案を批評させる）は、[models.md](models.md) の `design consultation` に定義されたすべての `<model>` に対して次のコマンドを実行する（`default` のときは `-m` / `--model` を省略する）。

```sh
# Codex
codex exec -m <model> -s read-only - < "$prompt"

# Claude Code
claude -p --model <model> < "$prompt"

# Antigravity CLI
agy --model <model> --print-timeout 300s -p "$(cat "$prompt")"
```

独立検証と敵対的レビューは、[models.md](models.md) の `independent review` の定義に従い次のコマンドを実行する（明示モデルが指定されている場合は `-m <model>` または `--model <model>` を付ける）。

```sh
# Claude Code
claude -p < "$prompt"

# Codex（コードレビュー特化なら codex exec review も使える）
codex exec - < "$prompt"

# Antigravity CLI
agy --print-timeout 300s -p "$(cat "$prompt")"
```

同一 worktree で同時に複数の書き込み系エージェントを走らせない。並列に試す場合や作業中の未コミット変更と衝突する場合は、`git worktree add`（または subagent の worktree 分離機能）で一時 worktree を分離するか、`editor-coordinator-mode` に切り替える。

一時 worktree を使う場合は、進行役が入力の受け渡しと結果の取込を行う。

1. 元の worktree の HEAD、staged / unstaged の差分、未追跡ファイルを確認し、タスクに必要な入力だけを選ぶ。
   追跡済みファイルの変更は `git diff --binary HEAD -- <対象パス>` で worktree 外のパッチに保存し、必要な未追跡ファイルは別途コピーする。
   対象に submodule がある場合は、そのパスと実際の HEAD を記録し、submodule 内でも必要な追跡済み変更を同じ方法でパッチに保存し、未追跡ファイルを別途コピーする。
   必要な入れ子の submodule にも同じ手順を適用する。
   元の index と作業ファイルは変更せず、秘密情報や無関係なファイルを渡さない。
2. 記録した HEAD を基点に一時 worktree を作り、入力パッチが空でない場合だけ `git apply --check` で確認してから適用する。
   空の場合は確認と適用を省略し、未追跡ファイルだけの場合も相対パスと権限を保って配置する。
   必要な submodule は一時 worktree 内で `git submodule update --init -- <対象パス>` により初期化し、記録した各 submodule の HEAD に合わせる。
   URL に接続できず初期化に失敗した場合は、一時 worktree の親リポジトリで `git -c protocol.file.allow=always -c 'submodule.<名前>.url=<元のローカル submodule の絶対パス>' submodule update --init -- '<対象パス>'` を実行してから、記録した HEAD に合わせる。
   `<名前>` は `.gitmodules` で対象パスに対応する submodule 名を使う。
   URL の上書きとローカル取得の許可はこのコマンドだけに限定し、元のリポジトリの設定を書き換えない。
   コミットがなければ元のローカル submodule から取得する。
   各 submodule 内でも空でない入力パッチだけを確認して適用し、未追跡ファイルを相対パスと権限を保って配置する。
   必要な入れ子の submodule にも同じ手順を適用する。
   subagent の仕組みが worktree を作る場合も、worker の編集開始前に同じ入力を反映する。
   入力反映直後の編集範囲のファイルを worktree 外に保存して比較基準とし、存在しないパスも記録する。
   各 submodule の実際の HEAD も比較基準に記録する。
   worker には一時 worktree の絶対パスと編集範囲を伝える。
3. worker の終了後、比較基準と完了後の編集範囲のスナップショットを `git diff --no-index --binary` で比較し、追加、削除、バイナリ、権限変更を含む worker 分だけの差分とテスト出力を監査する。
   `git diff HEAD` には渡した未コミット変更も含まれるため、そのまま取込用にしない。
   差分がある場合は、監査した差分から、パスをリポジトリ相対にしたバイナリ対応のパッチを作る。
   submodule は入れ子も含めて開始時と終了時の HEAD を比較し、ファイル差分とは別に更新先を記録する。
   HEAD が変わった submodule では、更新先の commit に元の staged / unstaged の変更と未追跡ファイルを復元した一時環境を比較基準として、worker 終了時との差分を作る。
   復元が競合する場合は取り込まず、現在の入力からやり直す。
   commit 間のファイル差分や親リポジトリの gitlink を内部ファイル用のパッチに含めない。
4. worker にファイル差分がない場合は、`git apply --check` と適用を省略し、HEAD の更新と結果の監査、必要な検証を続ける。
   ファイル差分がある場合は、元の worktree で対象ファイルが入力選定時から変わっていないことを確認する。
   HEAD が変わった submodule は、元の HEAD と staged / unstaged の変更、未追跡ファイルも入力選定時と一致することを確認する。
   更新先の commit が元の submodule に存在しなければ一時 worktree から取得し、元の変更を退避してから HEAD を更新し、ステージ状態も含めて復元したうえで内部ファイルのパッチを確認して適用する。
   この順序を入れ子の submodule にも適用し、ファイル差分がない空 commit への更新でも HEAD を反映する。
   HEAD 更新を伴わないファイル差分も、`git apply --check` が通ってからパッチを適用する。
   変更や競合があれば上書きや強制適用をせず、現在の入力からやり直す。
   元の staged / unstaged の変更と未追跡ファイルが保持されていることを確認し、取り込んだ差分を再監査して必要な検証を実行する。
   取込と検証が完了するまで一時 worktree と比較基準を残す。

委譲した結果は毎回自分で `git diff`、`git diff --cached` とテスト出力を読んで監査する。
`git status --untracked-files=all` で未追跡ファイルを確認し、その内容も読んで監査する。
修正ラウンドや再試行では、前回のセッションに継ぎ足すのではなく、元の指示、追加の決定、前回の差分と結果をまとめた新しいプロンプトで呼び直す。

## 応答の書き方

ユーザーにとって何が変わったかから書き始める。
各主張には根拠（実行したコマンドと観測結果、計測値、該当ファイルと行）か確信度（実測、コードからの推論、仮説）を添える。
自分で実行できる確認をユーザーに委ねない。環境制約で実行できなかった確認があれば、未検証として明記する。

## Playbooks

依頼を次の playbook に当てはめ、該当する `playbooks/<name>.md` を読んで手順をチェックリストに展開してから作業を始める。

- **Feature** ([playbooks/feature.md](playbooks/feature.md)): 機能追加や仕様変更
- **Bug fix** ([playbooks/bug-fix.md](playbooks/bug-fix.md)): 不具合の再現、原因特定、再現テスト先行の修正
- **Refactoring** ([playbooks/refactoring.md](playbooks/refactoring.md)): 契約を固定した構造改善
- **Investigation** ([playbooks/investigation.md](playbooks/investigation.md)): 読み取り専用のコード調査や選択肢比較
- **Prototype** ([playbooks/prototype.md](playbooks/prototype.md)): 使い捨てプロトタイプによる方針決定
- **Perf issue** ([playbooks/perf-issue.md](playbooks/perf-issue.md)): 計測に基づくパフォーマンス改善

どの playbook にも収まらない横断的な変更では、着手前に「検証可能な完了条件」「リスクの高い未知から並べた段階」「各段階の検証手段」を書き出し、各段階を上記の playbook に当てはめて 1 つずつ検証しながら進める。
