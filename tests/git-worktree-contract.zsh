#!/bin/zsh
set -eu

zmodload zsh/zpty
zmodload zsh/zselect

repo_root=${0:A:h:h}
temp_dir=$(mktemp -d)
temp_dir=${temp_dir:A}
trap 'zpty -d 2>/dev/null; rm -rf -- "$temp_dir"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
source "$repo_root/dotfiles/zsh/git-worktree.zsh"

fail() {
  print -ru2 -- "$case_name: $1"
  print -ru2 -- "$transcript"
  exit 1
}

peco() {
  cat >/dev/null
  cat "$fixture/selection"
  [[ -s "$fixture/selection" ]]
}

run_batch() {
  set +e
  print -r -- "$PATH" >"$fixture/path-before"
  whence -p git >"$fixture/git-before"
  git-worktree-remove-multiple
  local exit_code=$?
  print -r -- "$exit_code" >"$fixture/exit-code"
  print -r -- "$PATH" >"$fixture/path-after"
  whence -p git >"$fixture/git-after"
  git --version >"$fixture/git-version"
  print -r -- "$?" >"$fixture/git-exit-code"
  print -r -- CONTRACT_DONE
}

wait_for_output() {
  local expected=$1 chunk
  local deadline=$((SECONDS + 10))
  while [[ "$transcript" != *"$expected"* ]]; do
    if zpty -r -t batch chunk; then
      transcript+=$chunk
    elif (( SECONDS >= deadline )); then
      fail "出力を待機中にタイムアウトした: $expected"
    else
      zselect -t 10 || true
    fi
  done
}

run_case() {
  local mode=$1
  local fixture="$temp_dir/$mode"
  local first="$fixture/z first worktree" second="$fixture/a second worktree"
  local transcript=''
  mkdir -p "$fixture/main"
  git -C "$fixture/main" init -q
  print -r -- original >"$fixture/main/tracked.txt"
  git -C "$fixture/main" add tracked.txt
  git -C "$fixture/main" -c user.name=Test -c user.email=test@example.com \
    -c core.hooksPath=/dev/null commit -qm initial --no-gpg-sign
  git -C "$fixture/main" worktree add -qb first "$first"
  git -C "$fixture/main" worktree add -qb second "$second"

  local expected_exit=0
  case "$mode" in
    dirty-first)
      print -r -- changed >"$first/tracked.txt"
      expected_exit=1
      ;;
    dirty-last)
      print -r -- changed >"$second/tracked.txt"
      expected_exit=1
      ;;
    reject) expected_exit=1 ;;
  esac

  printf '%s\t[first]\n%s\t[second]\n' "$first" "$second" >"$fixture/selection"
  [[ "$mode" != cancel ]] || : >"$fixture/selection"

  cd "$fixture/main"
  zpty -b batch run_batch
  if [[ "$mode" != cancel ]]; then
    wait_for_output 'Proceed? [y/N] '
    [[ -d "$first" && -d "$second" ]] || fail "確認前に worktree が削除された"
    [[ "$transcript" == *"Removing 2 worktree(s):"*"  $first"*"  $second"* ]] \
      || fail "確認前の削除対象と順序が一致しない"
    if [[ "$mode" == reject ]]; then
      zpty -w -n batch n
    else
      zpty -w -n batch y
    fi
  fi
  wait_for_output CONTRACT_DONE
  zpty -d batch
  transcript=${transcript//$'\r'/}

  [[ "$(<"$fixture/exit-code")" == "$expected_exit" ]] || fail "終了コードが一致しない"
  cmp "$fixture/path-before" "$fixture/path-after" || fail "実行前後で PATH が変わった"
  cmp "$fixture/git-before" "$fixture/git-after" || fail "Git の解決先が変わった"
  [[ -s "$fixture/git-after" && -s "$fixture/git-version" ]] || fail "実行後に Git を解決できない"
  [[ "$(<"$fixture/git-exit-code")" == 0 ]] || fail "実行後に Git を起動できない"

  local worktrees=$(git worktree list --porcelain)
  [[ "$worktrees" == *"worktree $fixture/main"$'\n'* ]] || fail "メインの worktree が失われた"
  case "$mode" in
    approve)
      [[ ! -e "$first" && ! -e "$second" ]] || fail "承認した worktree が残っている"
      [[ "$worktrees" != *"worktree $first"* && "$worktrees" != *"worktree $second"* ]] \
        || fail "削除した worktree の登録が残っている"
      [[ "$transcript" == *"Removed: $first"$'\n'*"Removed: $second"$'\n'* ]] \
        || fail "選択順に削除されていない"
      ;;
    reject|cancel)
      [[ -d "$first" && -d "$second" ]] || fail "拒否・取消後に worktree が失われた"
      [[ "$worktrees" == *"worktree $first"* && "$worktrees" == *"worktree $second"* ]] \
        || fail "拒否・取消後に worktree の登録が失われた"
      [[ "$transcript" != *'Removed:'* && "$transcript" != *'Failed to remove:'* ]] \
        || fail "拒否・取消後に削除が実行された"
      if [[ "$mode" == reject ]]; then
        [[ "$transcript" == *'Aborted.'* ]] || fail "確認拒否が報告されない"
      else
        [[ "$transcript" != *'Proceed?'* ]] || fail "選択取消後に確認が表示された"
      fi
      ;;
    dirty-first|dirty-last)
      local dirty_worktree=$first clean_worktree=$second
      if [[ "$mode" == dirty-last ]]; then
        dirty_worktree=$second
        clean_worktree=$first
      fi
      [[ -d "$dirty_worktree" && "$(<"$dirty_worktree/tracked.txt")" == changed ]] \
        || fail "変更のある worktree が保護されていない"
      [[ ! -e "$clean_worktree" ]] || fail "変更のない worktree が削除されていない"
      [[ "$worktrees" == *"worktree $dirty_worktree"* && "$worktrees" != *"worktree $clean_worktree"* ]] \
        || fail "削除後の worktree の登録が一致しない"
      if [[ "$mode" == dirty-first ]]; then
        [[ "$transcript" == *"Failed to remove: $first"$'\n'*"Removed: $second"$'\n'* ]] \
          || fail "失敗後も選択順に削除が継続されていない"
      else
        [[ "$transcript" == *"Removed: $first"$'\n'*"Failed to remove: $second"$'\n'* ]] \
          || fail "末尾の削除失敗が報告されない"
      fi
      ;;
  esac
  cd "$repo_root"
  print -r -- "PASS: $case_name"
}

case_name='承認すると空白を含む2件の worktree を選択順に削除する'
run_case approve
case_name='確認を拒否すると2件とも保持する'
run_case reject
case_name='選択を取り消すと確認せず2件とも保持する'
run_case cancel
case_name='先頭の worktree に変更があっても後続の削除を続けて失敗を返す'
run_case dirty-first
case_name='末尾の worktree に変更があれば先頭だけ削除して失敗を返す'
run_case dirty-last
