---
name: github-artifact
description: GitHub の Issue や PR に Markdown / HTML のドキュメント(artifact)を置く、読む、更新する、消すときに使う。調査結果やレポートを Issue や PR の画面で読めるようにしたい、既存の artifact を最新に保ちたい、artifact 用の HTML を作りたい、といった依頼で使う。
---

# GitHub の Issue / PR に artifact を置く

Issue と PR には、Markdown か HTML のドキュメントを artifact として添付できる。
Issue では画面下部の一覧から右側のパネルに、PR では **Artifacts** タブに表示される。
どちらも public preview で、予告なく変わり得る。
この skill の内容は 2026-12-23 に REST API を実際に叩いて確かめた。食い違ったら API の応答と公式の docs を優先する。

- Issue: https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/using-artifacts-with-issues
- PR: https://docs.github.com/en/pull-requests/reference/pull-request-artifacts

## 置く前に

- public な repo の artifact は誰でも読める。
  頼まれていない内容を置かず、調査の途中経過や不具合の候補のように公開を意図しない内容は、置く前にユーザーに確認する。
- 同じ内容の artifact が既にないかを一覧で確かめ、あれば新しく作らずに更新する。
- PR の artifact は、PR の画面で Feature preview の **Pull Request Artifacts** を有効にしないと見えない。
  置いたあとにユーザーへ URL を伝えるときは、このことも添える。

## API を使う

`gh api` で REST API を直接呼ぶ。
`gh issue artifact` や `gh pr-artifact`(`gh extension install github/gh-pr-artifact`)は、入っている環境でだけ使える補助として扱う。

本文は JSON ファイルにして `--input` で渡す。
`-f` / `-F` で渡すと、長い本文や改行、記号が崩れることがある。

```bash
jq -n --arg name "$name" --rawfile body "$file" '{type: "generic", name: $name, body: $body}' > "$payload"
gh api -X POST "repos/$owner/$repo/issues/$number/artifacts" --input "$payload"
```

### 共通

- `type` は `generic`(Markdown)か `embedded_html`(HTML)。
  作ったあとで `type` は変えられない。
  変えたいときは別の名前で作り直す。消すと版の履歴も一緒に消えるので、元の artifact を消すかはユーザーに確認する。
- 名前は文字か数字で始まって終わり、間に使えるのは文字、数字、空白、`.`、`_`、`-` だけ。日本語も使える。
  PR では最大 231 文字で、数字だけの名前は使えない(PUT が 422 を返す。数字だけの値は artifact の番号として扱われる)。
- 名前を URL のパスに入れるときはエンコードする(空白は `%20`)。

### Issue

| 操作       | リクエスト                                                                                   |
| ---------- | -------------------------------------------------------------------------------------------- |
| 一覧       | `GET repos/{o}/{r}/issues/{n}/artifacts?per_page=100&page=N`                                 |
| 作成       | `POST repos/{o}/{r}/issues/{n}/artifacts` に `{type, name, body}`(`type` を省くと `generic`) |
| 本文の更新 | `PATCH repos/{o}/{r}/issues/{n}/artifacts/{number}` に `{body}`                              |
| 削除       | `DELETE repos/{o}/{r}/issues/{n}/artifacts/{number}`                                         |

- 名前は一意ではない。同じ名前で POST すると、上書きせずに別の artifact ができる。
  更新したいときは、一覧から名前で `number` を探して PATCH する。
- 一覧のページは、返った件数が `per_page` 未満になるまで `page` を増やして読む。
  `Link` ヘッダーが返らない時期があったので、`--paginate` には頼らない。

### PR

| 操作            | リクエスト                                                                                       |
| --------------- | ------------------------------------------------------------------------------------------------ |
| 作成 / 新しい版 | `PUT repos/{o}/{r}/pulls/{n}/artifacts/{name}` に `{type, body, commit_oid}`                     |
| 一覧            | `GET repos/{o}/{r}/pulls/{n}/artifacts?commit_oid=all&per_page=100`(`Link` ヘッダーでページング) |
| 1 件と版の履歴  | `GET repos/{o}/{r}/pulls/{n}/artifacts/{number}` が `{artifact, versions, has_next_page}` を返す |
| 本文の更新      | `PATCH repos/{o}/{r}/pulls/{n}/artifacts/{number か name}` に `{body, commit_oid}`               |
| 削除            | `DELETE repos/{o}/{r}/pulls/{n}/artifacts/{number か name}`                                      |

- 名前は作成者ごとのキーになる。PUT は、認証したユーザーが作った同じ名前の artifact が無ければ作成(201)、あれば新しい版を積む(200)。
  自分が置いた同じ目的のレポートは、同じ名前で PUT して最新に保つ。
- 名前で指定する PATCH と DELETE も、自分が作った artifact にしか当たらない(ほかの人のものは 404)。
  ほかの人が作った artifact は、一覧で `number` を探し、番号で指定する。
- 一覧は、既定では PR の今の head に紐づく版と、commit に紐づかない版しか返さない。
  古い commit に紐づけた artifact も含めて探すときは `commit_oid=all` を付ける。重複を確かめるときは必ず付ける。
- artifact はそれぞれ 1 つの commit に紐づく。
  PUT で `commit_oid` を省くと null で保存された。
  PATCH で省くと前の版の値を引き継ぐと docs にはあるが、試したときは null に戻った。
  PR の head(`gh api repos/{o}/{r}/pulls/{n} --jq .head.sha`)などを毎回明示する。
- `commit_oid` は 40 桁か 64 桁の 16 進数かしか確かめられない。存在しない commit でも通るので、渡す値は自分で確かめる。
- 画面の URL は API が返さない。`https://github.com/{o}/{r}/pull/{n}/artifacts/{number}` で組み立てる。

## 内容を作る

- Markdown(`generic`)は GitHub の Markdown として表示される。
- HTML(`embedded_html`)は 1 ファイルで完結させる。
  - JavaScript は動かない前提で書く。開閉は `<details>` か checkbox と `:checked` の CSS で作る。
  - CSS は `<style>` と `style` 属性が使え、`@keyframes` も動く。
  - 図は静的な SVG にする。Mermaid のように表示時に描く形は、テキストのまま表示される。
  - 画像は 1 行の data URI(`data:image/png;base64,...`)で埋め込む。相対パスの画像は表示されない。
  - パネルは横幅が狭い。図や表、コードは狭い幅でも読める大きさにする。
- 置いたあとは、Issue や PR の画面で表示を確かめてもらうよう、ユーザーに URL を伝える。
