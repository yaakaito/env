# env

開発環境の自動設定を提供するdotfiles/開発環境セットアップリポジトリです。シェル設定、VS Code拡張機能、devcontainerテンプレートが含まれています。

## セットアップ

```bash
git clone git@github.com:yaakaito/env.git ~/.env
cd ~/.env
./setup.sh
```

`setup.sh` が配置・インストールする内容は `setup.yaml` に定義されています。同期対象の追加・削除は `setup.yaml` を編集してください。`./setup.sh --check` で、端末に変更を加えずにリポジトリとの整合性だけを検証できます。

## 機能

### 1. シェル拡張機能

- **peco**: コマンド履歴とディレクトリナビゲーションのインタラクティブフィルタリング
  - `Ctrl+R` - インタラクティブなコマンド履歴検索
  - `Ctrl+S` - 最近のディレクトリからのインタラクティブなディレクトリナビゲーション
  - `lb` - pecoを使用したGitブランチ選択
- **Zsh autosuggestions**: コマンド補完
- **Zsh syntax highlighting**: シンタックスハイライト

### 2. Git Worktree

並行開発のための独立したworktreeを作成します。デフォルトでClaudeがブランチ名を生成します。

#### 使用方法

```bash
# worktree作成（Claudeがブランチ名を生成）
git-worktree-add "ログイン機能の追加"

# 明示的にブランチ名を指定
git-worktree-add -b feature/login

# オプション付き
git-worktree-add -b fix/typo --no-deps --no-copy

# worktree削除（pecoでインタラクティブに選択）
git-worktree-remove

# 複数worktreeをまとめて削除（pecoでCtrl+Spaceで複数選択）
git-worktree-remove-multiple
```

#### オプション

| オプション     | 説明                                         |
| -------------- | -------------------------------------------- |
| `-b, --branch` | ブランチ名を直接指定（Claude生成をスキップ） |
| `--no-deps`    | 依存関係インストールをスキップ               |
| `--no-copy`    | .envファイルのコピーをスキップ               |

#### 設定ファイル (.worktreerc)

リポジトリルートに `.worktreerc` を配置してカスタマイズできます：

```yaml
# コピーするファイル（glob対応）
copy:
  - .env
  - .env.local
  - packages/*/.env

# worktree作成後に実行するコマンド
run:
  - npm install
  - npm run build
```

デフォルト動作（.worktreerc なし）：

- コピー: `.env`, `packages/*/.env`, `apps/*/.env`
- 実行: パッケージマネージャーを自動検出してインストール

### 3. VS Code拡張機能

初回ターミナル起動時にVS Code拡張機能が自動インストールされます。

### 4. Git設定

- Gitユーザー設定とエイリアス
- 便利なGitエイリアス（`git co`, `git st`, `git sw`, `git ci`, `git push-force`）

### 5. コードフォーマット

[oxfmt](https://oxc.rs/docs/formatter.html)を使用。`.editorconfig`を自動検出するため設定ファイル不要。

```bash
# フォーマット実行
bunx oxfmt

# チェックのみ（CI用）
bunx oxfmt --check
```

## Agent Skills

`skills/` 以下のスキルは [Agent Skills 仕様](https://agentskills.io)（`skills/*/SKILL.md`）に従っていて、[`gh skill`](https://cli.github.com/manual/gh_skill) で管理できます。`setup.sh` 実行時は clone 済みのローカルリポジトリから全スキルがインストールされます。

```bash
# 個別にインストール（プロジェクトスコープ）
gh skill install yaakaito/env dig

# 全スキルを Claude Code のユーザースコープにインストール
gh skill install yaakaito/env --all --agent claude-code --scope user

# インストール前に内容を確認
gh skill preview yaakaito/env dig

# 公開前のバリデーション
gh skill publish --dry-run
```

### zip でダウンロード

Claude.ai などスキルを zip でアップロードする環境向けに、`main` の `skills/` が変わるたびに GitHub Actions（`.github/workflows/skill-zips.yaml`）が各スキルを zip にして [`skills` リリース](https://github.com/yaakaito/env/releases/tag/skills)に置きます。

| スキル                       | zip                                                                                                                           |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------- |
| adr-writer                   | [adr-writer.zip](https://github.com/yaakaito/env/releases/download/skills/adr-writer.zip)                                     |
| agents-md                    | [agents-md.zip](https://github.com/yaakaito/env/releases/download/skills/agents-md.zip)                                       |
| dev-mode                     | [dev-mode.zip](https://github.com/yaakaito/env/releases/download/skills/dev-mode.zip)                                         |
| dig                          | [dig.zip](https://github.com/yaakaito/env/releases/download/skills/dig.zip)                                                   |
| discuss                      | [discuss.zip](https://github.com/yaakaito/env/releases/download/skills/discuss.zip)                                           |
| gh-stack-reconcile           | [gh-stack-reconcile.zip](https://github.com/yaakaito/env/releases/download/skills/gh-stack-reconcile.zip)                     |
| github-create-pr             | [github-create-pr.zip](https://github.com/yaakaito/env/releases/download/skills/github-create-pr.zip)                         |
| github-create-umbrella-issue | [github-create-umbrella-issue.zip](https://github.com/yaakaito/env/releases/download/skills/github-create-umbrella-issue.zip) |
| github-fix-failed-workflow   | [github-fix-failed-workflow.zip](https://github.com/yaakaito/env/releases/download/skills/github-fix-failed-workflow.zip)     |
| research                     | [research.zip](https://github.com/yaakaito/env/releases/download/skills/research.zip)                                         |
| spawn-agy                    | [spawn-agy.zip](https://github.com/yaakaito/env/releases/download/skills/spawn-agy.zip)                                       |
| spawn-claude                 | [spawn-claude.zip](https://github.com/yaakaito/env/releases/download/skills/spawn-claude.zip)                                 |
| spawn-codex                  | [spawn-codex.zip](https://github.com/yaakaito/env/releases/download/skills/spawn-codex.zip)                                   |
| writing-tech-text            | [writing-tech-text.zip](https://github.com/yaakaito/env/releases/download/skills/writing-tech-text.zip)                       |
| ws-mode                      | [ws-mode.zip](https://github.com/yaakaito/env/releases/download/skills/ws-mode.zip)                                           |

ローカルでは `bin/build-skill-zips` で `dist/skills/` に同じ zip を作れます。

## Devcontainerテンプレート

以下のコマンドでdevcontainer、GitHub Actions、VS Code設定を一括セットアップできます：

### Deno

```bash
curl -fsSL https://raw.githubusercontent.com/yaakaito/env/main/bin/setup-repository | bash -s -- deno
```

### Node.js with pnpm

```bash
curl -fsSL https://raw.githubusercontent.com/yaakaito/env/main/bin/setup-repository | bash -s -- node-pnpm
```

### Bun

```bash
curl -fsSL https://raw.githubusercontent.com/yaakaito/env/main/bin/setup-repository | bash -s -- bun
```

### 新規ディレクトリに作成

```bash
curl -fsSL https://raw.githubusercontent.com/yaakaito/env/main/bin/setup-repository | bash -s -- deno my-project
```

### 対話モード（テンプレート選択）

```bash
curl -fsSL https://raw.githubusercontent.com/yaakaito/env/main/bin/setup-repository | bash
```

## 注意事項

- セットアップスクリプトは冪等性があり、複数回実行しても安全です
- VS CodeがGitの可視化、リンティング、AI支援のための拡張機能を含む主要エディタとして設定されます
- `claude --plugin-dir` でプラグインをテストできます
