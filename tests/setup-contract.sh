#!/usr/bin/env bash
set -eEuo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
temp_dir=$(mktemp -d "${TMPDIR:-/tmp}/setup-contract.XXXXXX")
trap 'rm -rf "$temp_dir"' EXIT

run_in_fixture() {
  env -i PATH="$PATH" HOME="$fixture/home" ZDOTDIR="$fixture/zdotdir" \
    XDG_CONFIG_HOME="$fixture/home/.config" XDG_CACHE_HOME="$fixture/home/.cache" \
    XDG_DATA_HOME="$fixture/home/.local/share" XDG_STATE_HOME="$fixture/home/.local/state" \
    GH_CONFIG_DIR="$fixture/home/.config/gh" GH_TELEMETRY=0 GH_NO_UPDATE_NOTIFIER=1 \
    "$@"
}

run_setup() {
  run_in_fixture bash ./setup.sh "$@"
}

assert_content() {
  diff -u <(printf '%s\n' "$2") "$1"
}

run_case() (
  fixture="$temp_dir/$1"
  case_name="$2"
  trap 'printf "FAIL: %s (line %s)\n" "$case_name" "$LINENO" >&2' ERR
  mkdir -p "$fixture/repo" "$fixture/home" "$fixture/zdotdir"
  cp "$repo_root/setup.sh" "$fixture/repo/setup.sh"
  cd "$fixture/repo"
  "$3"
  printf 'PASS: %s\n' "$case_name"
)

test_rerun() {
  mkdir -p bundle/nested
  printf 'file-v1\n' >settings
  printf 'regular-v1\n' >bundle/config
  printf 'hidden-v1\n' >bundle/.hidden
  printf 'nested-v1\n' >bundle/nested/config
  printf '# user zshrc\n' >"$fixture/zdotdir/.zshrc"
  cat >setup.yaml <<'YAML'
files:
  - settings -> ~/.config/settings
dirs:
  - bundle -> ~/.config/tool
installers:
  - printf 'installed\n' > ~/installer-marker
zshrc_source:
  - ~/.config/settings
run:
  - printf 'configured\n' > ~/run-marker
YAML

  run_setup

  assert_content "$fixture/home/.config/settings" 'file-v1'
  assert_content "$fixture/home/.config/tool/config" 'regular-v1'
  assert_content "$fixture/home/.config/tool/.hidden" 'hidden-v1'
  assert_content "$fixture/home/.config/tool/nested/config" 'nested-v1'
  assert_content "$fixture/home/installer-marker" 'installed'
  assert_content "$fixture/home/run-marker" 'configured'

  printf 'local-file\n' >"$fixture/home/.config/settings"
  printf 'local-regular\n' >"$fixture/home/.config/tool/config"
  printf 'local-hidden\n' >"$fixture/home/.config/tool/.hidden"
  printf 'local-nested\n' >"$fixture/home/.config/tool/nested/config"
  printf 'user-only\n' >"$fixture/home/.config/tool/user-only"
  printf 'file-v2\n' >settings
  printf 'regular-v2\n' >bundle/config
  printf 'hidden-v2\n' >bundle/.hidden
  printf 'nested-v2\n' >bundle/nested/config
  rm "$fixture/home/installer-marker"

  run_setup

  assert_content "$fixture/home/.config/settings" 'file-v2'
  assert_content "$fixture/home/.config/tool/config" 'regular-v2'
  assert_content "$fixture/home/.config/tool/.hidden" 'hidden-v2'
  assert_content "$fixture/home/.config/tool/nested/config" 'nested-v2'
  assert_content "$fixture/home/.config/tool/user-only" 'user-only'
  assert_content "$fixture/home/installer-marker" 'installed'
  assert_content "$fixture/zdotdir/.zshrc" '# user zshrc
source ~/.config/settings'
}

test_git_clones_rerun() {
  env -i PATH="$PATH" HOME="$fixture/home" git init --quiet "$fixture/upstream"
  printf 'plugin-v1\n' >"$fixture/upstream/plugin.zsh"
  env -i PATH="$PATH" HOME="$fixture/home" git -C "$fixture/upstream" add plugin.zsh
  env -i PATH="$PATH" HOME="$fixture/home" git -C "$fixture/upstream" \
    -c user.name='Setup test' -c user.email='setup-test@example.invalid' \
    -c commit.gpgsign=false commit --quiet -m 'Add fixture plugin'
  cat >setup.yaml <<YAML
git_clones:
  - $fixture/upstream -> ~/.zsh/plugin
YAML

  run_setup

  assert_content "$fixture/home/.zsh/plugin/plugin.zsh" 'plugin-v1'
  printf 'user-only\n' >"$fixture/home/.zsh/plugin/user-only"

  run_setup

  assert_content "$fixture/home/.zsh/plugin/plugin.zsh" 'plugin-v1'
  assert_content "$fixture/home/.zsh/plugin/user-only" 'user-only'
}

assert_skill_body() {
  awk '/^---$/ && delimiters < 2 { delimiters++; next } delimiters == 2 { print }' \
    "$1" >"$fixture/skill-body"
  diff -u --label '期待する本文' --label "$1" <(printf '%s\n' "$2") "$fixture/skill-body"
}

test_local_skills_install_set() {
  local name
  mkdir -p skills/demo-a skills/demo-b skills/references cc-plugins/demo/skills/plugin-only
  for name in demo-a demo-b; do
    printf -- '---\nname: %s\ndescription: 配置を検証するスキル。\n---\n%s の配布本文\n' \
      "$name" "$name" >"skills/$name/SKILL.md"
  done
  printf 'スキルではない参照資料\n' >skills/references/README.md
  cat >cc-plugins/demo/skills/plugin-only/SKILL.md <<'SKILL'
---
name: plugin-only
description: プラグインで配布するスキル。
---
プラグインの配布本文
SKILL
  cat >setup.yaml <<'YAML'
skills:
  - all -> claude-code
  - demo-b -> universal
YAML

  run_setup

  run_in_fixture gh skill list --agent claude-code --scope user --json skillName \
    --jq 'sort_by(.skillName)[].skillName' >"$fixture/claude-code-skills"
  assert_content "$fixture/claude-code-skills" 'demo-a
demo-b'
  run_in_fixture gh skill list --agent universal --scope user --json skillName \
    --jq 'sort_by(.skillName)[].skillName' >"$fixture/universal-skills"
  assert_content "$fixture/universal-skills" 'demo-b'
  assert_skill_body "$fixture/home/.claude/skills/demo-a/SKILL.md" 'demo-a の配布本文'
  assert_skill_body "$fixture/home/.claude/skills/demo-b/SKILL.md" 'demo-b の配布本文'
  assert_skill_body "$fixture/home/.agents/skills/demo-b/SKILL.md" 'demo-b の配布本文'
  [ ! -e "$fixture/home/.claude/skills/references" ]
  [ ! -e "$fixture/home/.agents/skills/references" ]

  case_name='ローカルスキルは再実行で配置集合を保ち、配布元の本文更新を両 agent に反映する'
  cat >skills/demo-b/SKILL.md <<'SKILL'
---
name: demo-b
description: 配置を検証するスキル。
---
demo-b の更新後の配布本文
SKILL

  run_setup

  run_in_fixture gh skill list --agent claude-code --scope user --json skillName \
    --jq 'sort_by(.skillName)[].skillName' >"$fixture/claude-code-skills"
  assert_content "$fixture/claude-code-skills" 'demo-a
demo-b'
  run_in_fixture gh skill list --agent universal --scope user --json skillName \
    --jq 'sort_by(.skillName)[].skillName' >"$fixture/universal-skills"
  assert_content "$fixture/universal-skills" 'demo-b'
  assert_skill_body "$fixture/home/.claude/skills/demo-b/SKILL.md" 'demo-b の更新後の配布本文'
  assert_skill_body "$fixture/home/.agents/skills/demo-b/SKILL.md" 'demo-b の更新後の配布本文'
}

test_check_rejects_missing_source() {
  cat >setup.yaml <<'YAML'
files:
  - missing -> ~/.config/settings
YAML

  if run_setup --check; then
    printf '存在しないコピー元の --check が成功しました\n' >&2
    return 1
  fi
}

test_invalid_source_preserves_state() {
  local section src mode file_source dir_source
  local args=()
  mkdir -p bundle wrong-files-source
  printf 'replacement\n' >settings
  printf 'directory-config\n' >bundle/config
  printf 'not-a-directory\n' >wrong-dirs-source
  printf 'existing\n' >"$fixture/home/settings"
  printf '# existing zshrc\n' >"$fixture/zdotdir/.zshrc"
  cp -R "$fixture/home" "$fixture/expected-home"
  cp -R "$fixture/zdotdir" "$fixture/expected-zdotdir"

  for section in files dirs; do
    for src in "wrong-$section-source" missing; do
      file_source=settings
      dir_source=bundle
      if [ "$section" = files ]; then
        file_source="$src"
      else
        dir_source="$src"
      fi
      cat >setup.yaml <<YAML
files:
  - settings -> ~/settings
  - settings -> ~/new-settings
  - $file_source -> ~/other-settings
dirs:
  - bundle -> ~/new-directory
  - $dir_source -> ~/other-directory
zshrc_source:
  - ~/settings
run:
  - touch ~/run-marker
YAML

      for mode in check apply; do
        case_name="不正なコピー元を変更前に拒否する: $section / $src / $mode"
        args=()
        if [ "$mode" = check ]; then
          args=(--check)
        fi
        if run_setup "${args[@]}" >"$fixture/output" 2>&1; then
          printf '不正なコピー元のセットアップが成功しました: %s\n' "$case_name" >&2
          return 1
        fi

        grep -F "$section entry '$src'" "$fixture/output"
        diff -ru "$fixture/expected-home" "$fixture/home"
        diff -ru "$fixture/expected-zdotdir" "$fixture/zdotdir"
        [ ! -e "$fixture/home/new-settings" ]
        [ ! -e "$fixture/home/new-directory" ]
        [ ! -e "$fixture/home/run-marker" ]
        printf 'PASS: %s\n' "$case_name"
      done
    done
  done
}

test_valid_source_kinds() {
  mkdir -p bundle/nested
  printf 'file-content\n' >settings
  printf 'directory-content\n' >bundle/config
  printf 'hidden-content\n' >bundle/.hidden
  printf 'nested-content\n' >bundle/nested/config
  ln -s settings settings-link
  ln -s bundle bundle-link
  printf '# existing zshrc\n' >"$fixture/zdotdir/.zshrc"
  cat >setup.yaml <<'YAML'
files:
  - settings -> ~/settings
  - settings-link -> ~/linked-settings
dirs:
  - bundle -> ~/directory
  - bundle-link -> ~/linked-directory
run:
  - touch ~/run-marker
YAML
  cp -R "$fixture/home" "$fixture/expected-home"
  cp -R "$fixture/zdotdir" "$fixture/expected-zdotdir"

  run_setup --check

  diff -ru "$fixture/expected-home" "$fixture/home"
  diff -ru "$fixture/expected-zdotdir" "$fixture/zdotdir"

  run_setup

  assert_content "$fixture/home/settings" 'file-content'
  assert_content "$fixture/home/linked-settings" 'file-content'
  diff -ru bundle "$fixture/home/directory"
  diff -ru bundle "$fixture/home/linked-directory"
  [ -f "$fixture/home/run-marker" ]
  diff -ru "$fixture/expected-zdotdir" "$fixture/zdotdir"
}

test_zshrc_sources() {
  local initial_state expected_existing
  mkdir -p "$fixture/home/.config"
  printf 'first_setting=first\n' >"$fixture/home/.config/first.zsh"
  printf 'second_setting=second\n' >"$fixture/home/.config/second.zsh"
  cat >setup.yaml <<'YAML'
zshrc_source:
  - ~/.config/first.zsh
  - ~/.config/second.zsh
YAML

  for initial_state in missing empty newline comment setting partial partial-reversed complete; do
    case_name="source 行の独立性と再実行時の内容一致: $initial_state"
    rm -f "$fixture/zdotdir/.zshrc"
    expected_existing=unset
    : >"$fixture/expected-zshrc"
    case "$initial_state" in
      missing) ;;
      empty) touch "$fixture/zdotdir/.zshrc" ;;
      newline | setting)
        expected_existing=existing
        if [ "$initial_state" = newline ]; then
          printf 'existing_setting=existing\n' >"$fixture/zdotdir/.zshrc"
        else
          printf 'existing_setting=existing' >"$fixture/zdotdir/.zshrc"
        fi
        printf 'existing_setting=existing\n' >"$fixture/expected-zshrc"
        ;;
      comment)
        printf '# source ~/.config/first.zsh' >"$fixture/zdotdir/.zshrc"
        printf '# source ~/.config/first.zsh\n' >"$fixture/expected-zshrc"
        ;;
      partial)
        printf 'source ~/.config/first.zsh' >"$fixture/zdotdir/.zshrc"
        ;;
      partial-reversed)
        printf 'source ~/.config/second.zsh' >"$fixture/zdotdir/.zshrc"
        ;;
      complete)
        printf 'source ~/.config/first.zsh\nsource ~/.config/second.zsh' >"$fixture/zdotdir/.zshrc"
        ;;
    esac
    case "$initial_state" in
      complete) cp "$fixture/zdotdir/.zshrc" "$fixture/expected-zshrc" ;;
      partial-reversed)
        printf 'source ~/.config/second.zsh\nsource ~/.config/first.zsh\n' >>"$fixture/expected-zshrc"
        ;;
      *)
        printf 'source ~/.config/first.zsh\nsource ~/.config/second.zsh\n' >>"$fixture/expected-zshrc"
        ;;
    esac

    run_setup

    cmp "$fixture/expected-zshrc" "$fixture/zdotdir/.zshrc"
    env -i PATH="$PATH" HOME="$fixture/home" ZDOTDIR="$fixture/zdotdir" zsh -f -c '
      set -eu
      source "$ZDOTDIR/.zshrc"
      printf "%s\n" "${existing_setting-unset}" "$first_setting" "$second_setting"
    ' >"$fixture/settings"
    assert_content "$fixture/settings" "$expected_existing
first
second"

    cp "$fixture/zdotdir/.zshrc" "$fixture/first-zshrc"
    run_setup
    cmp "$fixture/first-zshrc" "$fixture/zdotdir/.zshrc"
    printf 'PASS: %s\n' "$case_name"
  done
}

test_empty_zshrc_sources() {
  local initial_state attempt
  printf 'zshrc_source:\n' >setup.yaml
  for initial_state in missing empty newline comment setting; do
    case_name="空の zshrc_source は既存状態を保持する: $initial_state"
    rm -f "$fixture/zdotdir/.zshrc"
    case "$initial_state" in
      missing) ;;
      empty) touch "$fixture/zdotdir/.zshrc" ;;
      newline) printf 'existing_setting=existing\n' >"$fixture/zdotdir/.zshrc" ;;
      comment) printf '# user zshrc' >"$fixture/zdotdir/.zshrc" ;;
      setting) printf 'existing_setting=existing' >"$fixture/zdotdir/.zshrc" ;;
    esac
    if [ "$initial_state" != missing ]; then
      cp "$fixture/zdotdir/.zshrc" "$fixture/expected-zshrc"
    fi

    for attempt in first second; do
      run_setup

      if [ "$initial_state" = missing ]; then
        [ ! -e "$fixture/zdotdir/.zshrc" ]
      else
        cmp "$fixture/expected-zshrc" "$fixture/zdotdir/.zshrc"
      fi
    done
    printf 'PASS: %s\n' "$case_name"
  done
}

test_check_repository_manifest() {
  env -i PATH="$PATH" HOME="$fixture/home" ZDOTDIR="$fixture/zdotdir" bash "$repo_root/setup.sh" --check
}

test_check_preserves_state() {
  mkdir -p bundle skills/demo
  cat >skills/demo/SKILL.md <<'SKILL'
---
name: demo
description: 検査モードでの状態保持を検証するスキル。
---
demo の配布本文
SKILL
  printf 'replacement\n' >settings
  printf 'new-config\n' >bundle/config
  printf 'existing\n' >"$fixture/home/settings"
  printf '# existing zshrc\n' >"$fixture/zdotdir/.zshrc"
  cat >setup.yaml <<'YAML'
files:
  - settings -> ~/settings
dirs:
  - bundle -> ~/new-directory
skills:
  - demo -> claude-code
zshrc_source:
  - ~/settings
run:
  - touch ~/run-marker
YAML
  cp -R "$fixture/home" "$fixture/expected-home"
  cp -R "$fixture/zdotdir" "$fixture/expected-zdotdir"

  run_setup --check

  diff -ru "$fixture/expected-home" "$fixture/home"
  diff -ru "$fixture/expected-zdotdir" "$fixture/zdotdir"
}

test_invalid_argument_preserves_state() {
  printf 'replacement\n' >settings
  printf 'existing\n' >"$fixture/home/settings"
  printf '# existing zshrc\n' >"$fixture/zdotdir/.zshrc"
  cat >setup.yaml <<'YAML'
files:
  - settings -> ~/settings
zshrc_source:
  - ~/settings
run:
  - touch ~/run-marker
YAML
  cp -R "$fixture/home" "$fixture/expected-home"
  cp -R "$fixture/zdotdir" "$fixture/expected-zdotdir"

  if run_setup --chekc; then
    printf '不正な引数 --chekc でセットアップが成功しました\n' >&2
    return 1
  fi

  diff -ru "$fixture/expected-home" "$fixture/home"
  diff -ru "$fixture/expected-zdotdir" "$fixture/zdotdir"
  [ ! -e "$fixture/home/run-marker" ]
}

run_case rerun '再実行で管理対象を更新し、利用者のファイルを保持して source 行を重複させない' test_rerun
run_case git-clones-rerun 'Git リポジトリを取得し、再実行で取得内容と利用者のファイルを保持する' test_git_clones_rerun
run_case zshrc-sources 'source 行は初回から読み込め、再実行で内容が変わらない' test_zshrc_sources
run_case empty-zshrc-sources '空の zshrc_source は既存状態を保持する' test_empty_zshrc_sources
run_case local-skills 'all は有効なローカルスキルを展開し、指定した agent にだけ本文を配置する' test_local_skills_install_set
run_case missing-source '--check は存在しないコピー元を拒否する' test_check_rejects_missing_source
run_case invalid-source '不正なコピー元は両モードで拒否し、HOME と ZDOTDIR の内容を保持する' test_invalid_source_preserves_state
run_case valid-source '通常ファイル、ディレクトリと各種別へのシンボリックリンクを両モードで受理してコピーする' test_valid_source_kinds
run_case check-state '--check は既存内容を保持し、配置先と run の印ファイルを作らない' test_check_preserves_state
run_case invalid-argument '不正な引数は既存内容を保持して拒否し、run の印ファイルを作らない' test_invalid_argument_preserves_state
run_case repository-manifest '--check は実リポジトリの manifest と配布元の整合性を検証する' test_check_repository_manifest
