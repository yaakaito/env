---
name: github-create-issue
description: 会話で議論したタスクを、誰でも作業を始められるコンテキストを備えた GitHub の issue にまとめ、会話のログを issue の Markdown artifact に残す。内容と規模から通常 issue と umbrella issue を判断して振り分け、議論の途中で繰り返し実行して既存の issue と artifact を更新できる。
user-invocable: true
disable-model-invocation: true
---

# GitHub issue を作成する

会話で議論したタスクを GitHub issue にまとめる。
作成する issue は単体で読めば、この会話に参加していない人でも作業を始められる状態にする。
umbrella issue の場合は、親 issue と子 issue のそれぞれをこの状態にする。
会話を読まないと分からない前提を残さず、作業に必要なコードやドキュメント、関連 issue や PR、制約を本文に含める。

## 既存の issue を確かめる

議論の途中で繰り返し実行されるため、作成前に同等の issue を探す。
この会話で作成した issue を最優先の候補とし、なければ対象 repository の open issue を検索する。
候補があれば、ベースにしてよいかをユーザーに確認する。
どの候補を使うかを推測で決めない。

## 通常 issue か umbrella issue かを判断する

内容と規模から通常 issue と umbrella issue のどちらにするかを決める。
ユーザーが種別を指定している場合は、その指定に従う。

- 通常 issue: 1 つのまとまった作業や調査で完結し、子 issue に分ける必要がない場合
- umbrella issue: 複数の独立した作業単位や段階に分かれ、別々の PR や順序で進めるため、親 issue で全体像と依存関係を束ねて子 issue を管理すべき場合

既存の通常 issue を更新するときに規模が広がっていた場合は、その issue を umbrella issue に昇格する案を示す。

## 内容を固める

会話と引数から本文を組み立てる。
作業を始められる状態にするための情報が足りない場合は、不足点を挙げて質問する。
論点の深掘りが必要なら `/dig` を提案する。

umbrella issue にする場合は、子 issue を作るかどうかを実行のたびにユーザーに確認する。
作る場合は sub-issue として紐付ける。
既存の issue も sub-issue として取り込める。

## 会話のログを artifact に残す

本文には現在の結論だけを書き、そこに至った会話のログは issue の Markdown artifact に残す。
umbrella issue の場合は、親の umbrella issue に artifact を付ける。
本文だけを読む人が経緯にたどり着けるよう、本文から artifact の URL へリンクを張る。

artifact の名前は `conversation-log.md` に固定し、種類は `generic` を使う。
中身は会話のログを Markdown で整理したものとし、議論の流れ、検討した案と判断の根拠、必要な発言の抜粋を含める。
認証情報やトークンなどの秘匿情報、議論と無関係な雑談やツールの生ログは含めない。

artifact の作成と更新には `gh issue artifact` を使い、内容は一時ファイル経由で `--body-file` に渡す。

```bash
# 既存 artifact の確認
gh issue artifact list "$issue" --repo "$repo" --json number,name,url

# 新規作成
gh issue artifact create "$issue" --repo "$repo" --type generic --name "conversation-log.md" --body-file "$log_file"

# 既存 artifact の取得と更新
gh issue artifact view "$issue" "$artifact_number" --repo "$repo" --json body --jq .body
gh issue artifact edit "$issue" "$artifact_number" --repo "$repo" --body-file "$log_file"
```

既存の issue を更新するときは `conversation-log.md` の有無を確認する。
存在すれば内容を読み、既存の記録を残したまま未記録の議論だけを新しい節として追記する。
存在しなければ新規作成する。
`gh issue artifact` が環境やリポジトリ設定で使えない場合は、コメントで勝手に代替せず、エラー内容を報告して扱いをユーザーに確認する。

## 公開する

公開前に下書きの全文ではなく内容のサマリーと構造を提示し、一度の承認を得てから公開する。
提示には次の項目を含める。

- 種別（通常 issue か umbrella issue か）と判断理由
- 新規作成か既存 issue の更新か。更新時は本文の変更点と umbrella issue への昇格有無も含める
- issue のタイトル。umbrella issue で子 issue がある場合は、親子関係、各タイトル、新規作成か既存 issue の取り込みかも含める
- `conversation-log.md` artifact の新規作成か追記か

ユーザーが全文を求めた場合は、その部分の下書きを示す。
公開は次の順に進める。

1. issue を作成または更新する
2. `conversation-log.md` artifact を作成または更新する
3. `gh issue artifact list` で得た artifact の URL を本文にリンクする
4. umbrella issue で子 issue がある場合は、sub-issue を作成して紐付ける

公開後、作成または更新した issue と artifact の URL を報告する。

## ユーザーからの追加 context

$ARGUMENTS
