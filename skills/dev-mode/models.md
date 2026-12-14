# dev-mode Models

`dev-mode` の委譲先とセカンドオピニオンで使うモデルの単一ソース。
利用するモデルや優先順を変更するときはこのファイルだけを編集する。

```text
# 1 行 1 ロール。行を消すと既定（subagents は inherit-parent、外部 CLI は default）にフォールバックする。
# 値の形式:
#   inherit-parent     : 親エージェントと同じモデルを使う（subagent のモデル指定を省略）
#   <harness>:<model>  : 外部 CLI にモデルを指定する（<model> が default ならモデル指定フラグを省略）
# カンマ区切りのリストは優先順。セカンドオピニオン系ロールでは進行役と同じハーネスを除外して選ぶ。

subagents: inherit-parent
design consultation: codex:gpt-6.3-astra, claude:fable, agy:gemini-4-carbon-high
independent review: codex:default, claude:default, agy:default
```

## 選択ルール

- **`subagents`**: 進行役と同じハーネスの subagent に適用する。`inherit-parent` のときはモデル指定を省略する。
- **`design consultation`**: 進行役と同じハーネスを除外した候補から、リスト順に 1〜2 個を選ぶ。長いプロンプトは引数長制限を避けるため `agy` を除外し、`claude` または `codex` を選ぶ。
- **`independent review`**: 進行役と同じハーネスを除外した候補から、リストの先頭の 1 個を選ぶ。長いプロンプトは同様に `agy` を除外する。
- **欠落や拒否時のフォールバック**:
  - ロール行が無い場合は、`subagents` は `inherit-parent`、外部 CLI は各 CLI の `default` にフォールバックする。
  - 指定したモデル名が CLI に拒否された場合、そのモデル名は再試行しない。同じハーネスの `default` またはリスト上の次の適格なハーネスへフォールバックし、結果報告に明記する。

## ハーネスごとのモデル指定フラグ

`<model>` が `default` のときはフラグを省略し、各 CLI の既定モデルを使う。

| ハーネス | 明示指定フラグ | `default` の扱い |
| --- | --- | --- |
| `codex` | `-m <model>` | 省略 |
| `claude` | `--model <model>` | 省略 |
| `agy` | `--model <model>` | 省略 |
