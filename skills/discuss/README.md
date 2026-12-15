# discuss

discuss はファイルを編集せずに議論に入るモードへ切り替える Skill である。設計への合意だけではファイルを変更せず、実装や編集を明示的に依頼されたときに議論モードを終える。

そのうえで、曖昧な会話から設計判断や実行可能なプロンプトをまとめるために、Lauren Tan (poteto) の [pstack](https://github.com/cursor/plugins/tree/main/pstack)（`cursor/plugins`）に含まれる [reframe](https://github.com/cursor/plugins/blob/main/pstack/skills/reframe/SKILL.md) と [sharpen](https://github.com/cursor/plugins/blob/main/pstack/skills/sharpen/SKILL.md) の考え方を取り入れ、議論の進め方に次の要素を組み込んでいる。

- ユーザーの言葉や関連するコード、ログ、仕様書といった一次素材から出発し、複数の問題に解釈できるときは候補と見分け方を整理してから絞る。
- 作られるものが大きく変わる専門用語を選び、平易な意味、ユーザーの発言との対応、その語によってエージェントへ何を頼めるようになるかを添えて示す。同じ構造の問題を解いた隣接分野があれば、引き継げる点、類推が崩れる点、持ち帰れる用語も挙げ、見落としている制約や失敗モードを指摘する。
- 専門家が確認する観点や外部検証の手段を挙げ、実行時の実験で決められる選択とユーザーが判断すべき仕様や好みを分ける。
- 議論が収束したら不要な質問を増やさず、決定事項と未決事項を短くまとめるか、実行向けの簡潔なプロンプトとして書き出す。

未確定の判断を設計ツリーに沿って詰め、そのまま実行や引き継ぎに使えるプロンプトへ仕上げたいときは `dig` を組み合わせる。外部の先行事例や一次資料の調査が必要なときは `research` を、タスクを GitHub の issue や umbrella issue にまとめたいときは `github-create-issue` を使う。
