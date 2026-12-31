#!/usr/bin/env bash
set -eEuo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
status_line="$repo_root/dotfiles/.claude/status-line.sh"
temp_dir=$(mktemp -d "${TMPDIR:-/tmp}/status-line-contract.XXXXXX")
trap 'rm -rf "$temp_dir"' EXIT
mkdir -p "$temp_dir/home" "$temp_dir/template" "$temp_dir/outside"

run_in_fixture() {
  env -i PATH="$PATH" HOME="$temp_dir/home" \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    GIT_CONFIG_COUNT=3 \
    GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null \
    GIT_CONFIG_KEY_1=commit.gpgsign GIT_CONFIG_VALUE_1=false \
    GIT_CONFIG_KEY_2=core.autocrlf GIT_CONFIG_VALUE_2=false \
    "$@"
}

fixture_git() {
  run_in_fixture git "$@"
}

commit_baseline() {
  printf 'keep\nold\n' >sample.txt
  fixture_git add sample.txt
  fixture_git -c user.name=Test -c user.email=test@example.invalid \
    commit --quiet -m 'テストの初期状態'
}

assert_status() {
  local expected
  expected="${modelpart}$(printf '\033[0;37m%s ' "$PWD")$1$(printf '\033[0m')"
  printf '%s\n' "$input" | run_in_fixture bash "$status_line" \
    >"$temp_dir/output" 2>"$temp_dir/stderr"
  diff -u <(printf '%s' "$expected") "$temp_dir/output"
  if [ -s "$temp_dir/stderr" ]; then
    cat "$temp_dir/stderr" >&2
    return 1
  fi
}

assert_clean() {
  assert_status "$(printf '\033[0;36m[\033[1;34m⎇ main\033[0;36m] ')"
}

assert_changes() {
  local gitpart
  gitpart=$(printf '\033[0;36m[\033[1;34m⎇ main\033[0;36m] ✗ \033[1;32m+%d \033[1;31m-%d' "$1" "$2")
  if [ "${3:-0}" -gt 0 ]; then
    gitpart="${gitpart}$(printf ' \033[1;33m📄%d' "$3")"
  fi
  assert_status "$gitpart "
}

run_case() (
  case_name="$2"
  trap 'printf "FAIL: %s (line %s)\n" "$case_name" "$LINENO" >&2' ERR
  mkdir -p "$temp_dir/$1/repo with spaces"
  cd "$temp_dir/$1/repo with spaces"
  fixture_git init --quiet --initial-branch=main --template="$temp_dir/template"
  input=$(jq -n --arg dir "$PWD" \
    '{model:{display_name:"Test Model"},effort:{level:"high"},workspace:{current_dir:$dir}}')
  modelpart=$(printf '\033[0;35mTest Model\033[0;90m(high)\033[0m ')
  "$3"
  printf 'PASS: %s\n' "$case_name"
)

test_clean() {
  commit_baseline
  assert_clean
}

test_unstaged() {
  commit_baseline
  printf 'keep\nnew\nextra\n' >sample.txt
  assert_changes 2 1
}

test_staged() {
  commit_baseline
  printf 'keep\nnew\nextra\n' >sample.txt
  fixture_git add sample.txt
  assert_changes 2 1
}

test_mixed() {
  commit_baseline
  printf 'keep\nnew\nextra\n' >sample.txt
  fixture_git add sample.txt
  printf 'keep\nnewest\nextra\ntail\n' >sample.txt
  assert_changes 4 2
}

test_untracked() {
  commit_baseline
  printf 'one\ntwo\n' >first.txt
  printf 'three\nfour\nfive\n' >second.txt
  assert_changes 5 0 2
}

test_mixed_untracked() {
  test_mixed
  printf 'one\ntwo\n' >first.txt
  printf 'three\nfour\nfive\n' >second.txt
  assert_changes 9 2 2
}

test_staged_addition() {
  commit_baseline
  printf 'one\ntwo\nthree\n' >new.txt
  fixture_git add new.txt
  assert_changes 3 0
}

test_staged_deletion() {
  commit_baseline
  fixture_git rm --quiet sample.txt
  assert_changes 0 2
}

test_unstaged_deletion() {
  commit_baseline
  rm sample.txt
  assert_changes 0 2
}

test_unborn() {
  assert_clean
  printf 'one\ntwo\nthree\n' >new.txt
  assert_changes 3 0 1
  fixture_git add new.txt
  assert_changes 3 0
}

test_ignored() {
  commit_baseline
  mkdir -p .git/info
  printf 'ignored.txt\n' >.git/info/exclude
  printf 'one\ntwo\n' >ignored.txt
  assert_clean
}

test_empty() {
  commit_baseline
  touch empty.txt
  assert_clean
  fixture_git add empty.txt
  assert_clean
}

test_binary() {
  commit_baseline
  printf '\000old\n' >binary.dat
  fixture_git add binary.dat
  fixture_git -c user.name=Test -c user.email=test@example.invalid \
    commit --quiet -m 'バイナリを追加'
  printf '\000new\nextra\n' >binary.dat
  assert_clean
  fixture_git add binary.dat
  assert_clean
}

test_untracked_binary() {
  commit_baseline
  printf '\000data' >binary.dat
  assert_clean
  printf '\000one\n\000two\n' >binary.dat
  assert_changes 2 0 1
}

test_model_without_effort() {
  commit_baseline
  input=$(jq 'del(.effort)' <<<"$input")
  modelpart=$(printf '\033[0;35mTest Model\033[0m ')
  assert_clean
}

test_without_model() {
  commit_baseline
  input=$(jq 'del(.model)' <<<"$input")
  modelpart=""
  assert_clean
}

test_outside_git() {
  cd "$temp_dir/outside"
  input=$(jq --arg dir "$PWD" '.workspace.current_dir = $dir' <<<"$input")
  assert_status ""
}

test_ahead_behind() {
  commit_baseline
  fixture_git update-ref refs/remotes/origin/main HEAD
  fixture_git checkout --quiet -b feature
  fixture_git -c user.name=Test -c user.email=test@example.invalid \
    commit --quiet --allow-empty -m '作業ブランチを進める'
  assert_status "$(printf '\033[0;36m[\033[1;34m⎇ feature \033[1;33m↑1\033[0;36m] ')"
  fixture_git checkout --quiet main
  fixture_git -c user.name=Test -c user.email=test@example.invalid \
    commit --quiet --allow-empty -m 'ベースブランチを進める'
  fixture_git update-ref refs/remotes/origin/main HEAD
  fixture_git checkout --quiet feature
  assert_status "$(printf '\033[0;36m[\033[1;34m⎇ feature \033[1;33m↑1↓1\033[0;36m] ')"
  fixture_git reset --quiet --hard main~1
  assert_status "$(printf '\033[0;36m[\033[1;34m⎇ feature \033[1;33m↓1\033[0;36m] ')"
}

run_case clean '変更がない場合は差分を表示しない' test_clean
run_case unstaged '未ステージの追加・削除行数を表示する' test_unstaged
run_case staged 'ステージ後も追加・削除行数を表示する' test_staged
run_case mixed '同じファイルのステージ済みと未ステージの行数を合算する' test_mixed
run_case untracked '複数の未追跡ファイルの行数と件数を表示する' test_untracked
run_case mixed-untracked 'ステージ済み・未ステージ・未追跡の行数を合算する' test_mixed_untracked
run_case staged-addition 'ステージ済みの新規ファイルの行数を表示する' test_staged_addition
run_case staged-deletion 'ステージ済みのファイル削除の行数を表示する' test_staged_deletion
run_case unstaged-deletion '未ステージのファイル削除の行数を表示する' test_unstaged_deletion
run_case unborn '初回コミット前もステージ前後の行数を表示する' test_unborn
run_case ignored '無視対象だけの場合は差分を表示しない' test_ignored
run_case empty '空ファイルだけの場合はステージ前後とも差分を表示しない' test_empty
run_case binary 'バイナリの変更だけの場合はステージ前後とも差分を表示しない' test_binary
run_case untracked-binary '未追跡バイナリも改行数に応じて表示する' test_untracked_binary
run_case model-without-effort 'effort がなくてもモデル名を表示する' test_model_without_effort
run_case without-model 'モデル名がなくてもディレクトリとブランチを表示する' test_without_model
run_case outside-git 'Git 管理外でもモデル名とディレクトリを表示する' test_outside_git
run_case ahead-behind 'ブランチ名と ahead・behind の数値と色を維持する' test_ahead_behind
