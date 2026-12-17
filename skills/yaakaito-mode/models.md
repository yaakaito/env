# yaakaito-mode Models

`yaakaito-mode` の委譲先とセカンドオピニオンで使うモデルの単一ソース。
利用するモデルや優先順を変更するときはこのファイルだけを編集する。

```text
# 1 行 1 ロール。行を消すと既定（subagents は inherit-parent、外部 CLI は default）にフォールバックする。
# 値の形式:
#   inherit-parent     : 親エージェントと同じモデルを使う（subagent のモデル指定を省略）
#   <harness>:<model>  : 外部 CLI にモデルを指定する（<model> が default ならモデル指定フラグを省略）
# カンマ区切りのリストの扱い（全件実行か優先順か、同一ハーネスの扱い）は下の「選択ルール」に従う。

subagents: inherit-parent
design consultation: codex:gpt-6.3-astra, claude:fable, agy:gemini-4-carbon-high
independent review: codex:default, claude:default, agy:default
```

## 選択ルール

- **`subagents`**: 進行役と同じハーネスの subagent に適用する。`inherit-parent` のときはモデル指定を省略する。
- **`design consultation`**: 進行役と同じハーネスを含め、リストに定義したすべてのモデルから設計レビューを受ける。長いプロンプトを `agy` に渡すときは、引数長制限を避けるため本文を展開せず一時ファイルを読む短い指示を渡す。
- **`independent review`**: 進行役と同じハーネスを除外した候補から、リストの先頭の 1 個を選ぶ。長いプロンプトは引数長制限を避けるため `agy` を除外する。
- **欠落や拒否時のフォールバック**:
  - ロール行が無い場合は、`subagents` は `inherit-parent`、外部 CLI は各 CLI の `default` にフォールバックする。
  - 指定したモデル名が CLI に拒否された場合、そのモデル名は再試行しない。`design consultation` では同じハーネスの `default` に、`independent review` では同じハーネスの `default` またはリスト上の次の適格なハーネスへフォールバックし、結果報告に明記する。

## ハーネスごとのモデル指定フラグ

`<model>` が `default` のときはフラグを省略し、各 CLI の既定モデルを使う。

| ハーネス | 明示指定フラグ | `default` の扱い |
| --- | --- | --- |
| `codex` | `-m <model>` | 省略 |
| `claude` | `--model <model>` | 省略 |
| `agy` | `--model <model>` | 省略 |
