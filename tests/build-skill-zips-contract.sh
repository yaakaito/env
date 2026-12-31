#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
temp_dir="$(mktemp -d)"
trap 'rm -r "$temp_dir"' EXIT

fail() {
  echo "$case_name: $1" >&2
  exit 1
}

case_name="複数のスキルの構造と内容を保持する"
echo "$case_name"
valid_repo="$temp_dir/valid"
mkdir -p "$valid_repo/bin" "$valid_repo/skills/demo-skill/references" \
  "$valid_repo/skills/second-skill/references"
cp "$repo_root/bin/build-skill-zips" "$valid_repo/bin/"
cat > "$valid_repo/skills/demo-skill/SKILL.md" <<'EOF'
---
name: demo-skill
description: 配布内容を検証するスキル。
---
# Demo skill

[参照資料](references/r.md)を読む。
EOF
cat > "$valid_repo/skills/demo-skill/references/r.md" <<'EOF'
# 参照資料

この内容をスキルと一緒に配布する。
EOF
cat > "$valid_repo/skills/second-skill/SKILL.md" <<'EOF'
---
name: second-skill
description: 別の配布内容を検証するスキル。
---
# Second skill

[別の参照資料](references/r.md)を読む。
EOF
cat > "$valid_repo/skills/second-skill/references/r.md" <<'EOF'
# 別の参照資料

この内容を2個目のスキルと一緒に配布する。
EOF

if ! bash "$valid_repo/bin/build-skill-zips" "$valid_repo/output"; then
  fail "ビルドが失敗した"
fi
for skill_name in demo-skill second-skill; do
  archive="$valid_repo/output/$skill_name.zip"
  [ -f "$archive" ] || fail "$skill_name.zip が生成されていない"
  unzip -Z1 "$archive" > "$temp_dir/entries"
  while IFS= read -r entry; do
    case "$entry" in
      "$skill_name"/*) ;;
      *) fail "$skill_name/ 配下にないエントリ: $entry" ;;
    esac
  done < "$temp_dir/entries"
  unzip -p "$archive" "$skill_name/SKILL.md" > "$temp_dir/SKILL.md"
  cmp "$valid_repo/skills/$skill_name/SKILL.md" "$temp_dir/SKILL.md" \
    || fail "$skill_name/SKILL.md の内容が一致しない"
  unzip -p "$archive" "$skill_name/references/r.md" > "$temp_dir/r.md"
  cmp "$valid_repo/skills/$skill_name/references/r.md" "$temp_dir/r.md" \
    || fail "$skill_name/ の参照資料の内容が一致しない"
done

case_name="再生成した ZIP に本文の更新と参照資料の削除を反映する"
echo "$case_name"
cat > "$valid_repo/skills/demo-skill/SKILL.md" <<'EOF'
---
name: demo-skill
description: 配布内容を検証するスキル。
---
# Updated demo skill

参照資料を削除し、この本文だけを配布する。
EOF
rm "$valid_repo/skills/demo-skill/references/r.md"

if ! bash "$valid_repo/bin/build-skill-zips" "$valid_repo/output"; then
  fail "再ビルドが失敗した"
fi
archive="$valid_repo/output/demo-skill.zip"
unzip -p "$archive" demo-skill/SKILL.md > "$temp_dir/SKILL.md"
cmp "$valid_repo/skills/demo-skill/SKILL.md" "$temp_dir/SKILL.md" \
  || fail "再生成した SKILL.md に本文の更新が反映されていない"
unzip -Z1 "$archive" > "$temp_dir/entries"
if grep -Fxq 'demo-skill/references/r.md' "$temp_dir/entries"; then
  fail "削除した参照資料が ZIP に残っている"
fi

case_name="ディレクトリ名と name が異なるスキルを拒否する"
echo "$case_name"
invalid_repo="$temp_dir/invalid"
mkdir -p "$invalid_repo/bin" "$invalid_repo/skills/demo-skill"
cp "$repo_root/bin/build-skill-zips" "$invalid_repo/bin/"
cat > "$invalid_repo/skills/demo-skill/SKILL.md" <<'EOF'
---
name: other-skill
description: name がディレクトリ名と異なるスキル。
---
EOF

if bash "$invalid_repo/bin/build-skill-zips" "$invalid_repo/output"; then
  fail "name が不一致でもビルドが成功した"
fi
[ ! -e "$invalid_repo/output/demo-skill.zip" ] \
  || fail "name が不一致のスキルの zip が生成された"

case_name="frontmatter に name がなく本文にだけあるスキルを拒否する"
echo "$case_name"
body_name_repo="$temp_dir/body-name"
mkdir -p "$body_name_repo/bin" "$body_name_repo/skills/demo-skill"
cp "$repo_root/bin/build-skill-zips" "$body_name_repo/bin/"
cat > "$body_name_repo/skills/demo-skill/SKILL.md" <<'EOF'
---
description: 本文のコード例にだけ name があるスキル。
---
# Demo skill

```yaml
name: demo-skill
```
EOF

if bash "$body_name_repo/bin/build-skill-zips" "$body_name_repo/output"; then
  fail "frontmatter に name がなくてもビルドが成功した"
fi
[ ! -e "$body_name_repo/output/demo-skill.zip" ] \
  || fail "frontmatter に name がないスキルの zip が生成された"

case_name="実リポジトリの生成 ZIP の集合が README の配布一覧と一致する"
echo "$case_name"
if ! bash "$repo_root/bin/build-skill-zips" "$temp_dir/real-skills"; then
  fail "実リポジトリのスキルのビルドが失敗した"
fi
if ! grep -oE 'https://github\.com/yaakaito/env/releases/download/skills/[[:alnum:]_-]+\.zip' "$repo_root/README.md" \
  | sed 's@.*/@@' | LC_ALL=C sort -u > "$temp_dir/expected-zips"; then
  fail "README に配布 ZIP の URL がないか、読み取れない"
fi
find "$temp_dir/real-skills" -maxdepth 1 -type f -name '*.zip' -exec basename {} \; \
  | LC_ALL=C sort -u > "$temp_dir/actual-zips"
diff -u "$temp_dir/expected-zips" "$temp_dir/actual-zips" \
  || fail "生成 ZIP の集合が README の配布一覧と一致しない"
