# yaakaito-mode

yaakaito-mode は単一セッション内でタスク種別ごとの playbook に沿って設計、実装、検証を進めるための開発モードである。

このスキルは Lauren Tan (poteto) の [pstack](https://github.com/cursor/plugins/tree/main/pstack)（`cursor/plugins`）を参考にして作成した。主な参照元は次のとおりである。

- [poteto-mode](https://github.com/cursor/plugins/tree/main/pstack/skills/poteto-mode): 進行役と subagent の役割分担、`worker.md` の共通契約、playbook 駆動の進行、および各 principle
- [setup-pstack](https://github.com/cursor/plugins/tree/main/pstack/skills/setup-pstack): ロール別のモデル定義、優先順プール、フォールバックの設計（[models.md](models.md)）

yaakaito-mode では、`claude`、`codex`、`agy` をまたいで使う前提に合わせて次の点を調整している。

- 実装、テストの作成、探索は自身のハーネスの subagent に任せ、設計レビューは [models.md](models.md) の `design consultation` に定義した全モデルの CLI 非対話実行に、独立検証は自身とは異なるハーネスの CLI 非対話実行に割り当てる。
- モデル定義は端末側のルールファイルではなくリポジトリ内の [models.md](models.md) に置き、playbook は日常の開発で使う 6 種に絞っている。
