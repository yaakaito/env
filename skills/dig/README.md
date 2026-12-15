# dig

dig は Matt Pocock の [grilling](https://github.com/mattpocock/skills/blob/main/skills/productivity/grilling/SKILL.md) をベースにしたインタビュー用 Skill である。
[commit `85f83d3`](https://github.com/mattpocock/skills/blob/85f83d3fde1d3a90d5c9a657f6998c79a6c37308/skills/productivity/grilling/SKILL.md) の本文を基に、質問の依存関係、ラウンドごとの進行、事実調査の基本構造は原文に準拠している。

それに加え、Lauren Tan (poteto) の [pstack](https://github.com/cursor/plugins/tree/main/pstack)（`cursor/plugins`）に含まれる [sharpen](https://github.com/cursor/plugins/blob/main/pstack/skills/sharpen/SKILL.md) と [reframe](https://github.com/cursor/plugins/blob/main/pstack/skills/reframe/SKILL.md) の考え方を取り入れ、次の点を拡張している。

- 設計ツリーを掘るときは、専門家が確認する観点、一次素材、具体的な手法やツール、外部検証を含め、作業範囲を広げずにタスクの中身を深く詰める。
- プロトタイプやベンチマークなどの実験で客観的に決められる選択はユーザーに推測させず、実験項目として記録する。実験で決められない仕様や好みの判断だけを質問する。
- すべての分岐を確認し終えたら、合意した内容、一次素材、外部検証、実験項目を盛り込み、そのまま実行や引き継ぎに使えるプロンプトにまとめる。後続の実行タスクがない場合は、決定事項と未決事項を要約する。

また、grilling の質問表示例を次の回答形式に置き換えている。

- 各ラウンドで質問できる項目が5問以下ならチャット、6問以上なら HTML 質問票を使う。ユーザーの形式指定を優先する。
- 選択肢に加えて自由記入を受け付け、進捗を表示する。推奨回答とユーザーの回答を区別する。
- HTML 質問票は同梱のテンプレート（`assets/questionnaire.html`）に質問データを埋め込んで作る。未回答を含めて回答をコピーでき、クリップボードを使えない場合もテキストを選択できる。テンプレートを使うため、提示前の動作確認は行わない。

質問できる項目をすべて同じラウンドで提示し、回答後に次の質問を組み直す原則は変えない。

grilling の著作権表示と MIT ライセンス全文は [LICENSE.grilling](LICENSE.grilling) に収録している。
