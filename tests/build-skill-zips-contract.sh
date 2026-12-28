#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
temp_dir="$(mktemp -d)"
trap 'rm -r "$temp_dir"' EXIT

fail() {
  echo "$case_name: $1" >&2
  exit 1
}

case_name="正常なスキルの構造と内容を保持する"
echo "$case_name"
valid_repo="$temp_dir/valid"
mkdir -p "$valid_repo/bin" "$valid_repo/skills/demo-skill/references"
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

if ! bash "$valid_repo/bin/build-skill-zips" "$valid_repo/output"; then
  fail "ビルドが失敗した"
fi
archive="$valid_repo/output/demo-skill.zip"
[ -f "$archive" ] || fail "demo-skill.zip が生成されていない"
unzip -Z1 "$archive" > "$temp_dir/entries"
while IFS= read -r entry; do
  case "$entry" in
    demo-skill/*) ;;
    *) fail "demo-skill/ 配下にないエントリ: $entry" ;;
  esac
done < "$temp_dir/entries"
unzip -p "$archive" demo-skill/SKILL.md > "$temp_dir/SKILL.md"
cmp "$valid_repo/skills/demo-skill/SKILL.md" "$temp_dir/SKILL.md" \
  || fail "SKILL.md の内容が一致しない"
unzip -p "$archive" demo-skill/references/r.md > "$temp_dir/r.md"
cmp "$valid_repo/skills/demo-skill/references/r.md" "$temp_dir/r.md" \
  || fail "参照資料の内容が一致しない"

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

case_name="実リポジトリのスキルをビルドできる"
echo "$case_name"
if ! bash "$repo_root/bin/build-skill-zips" "$temp_dir/real-skills"; then
  fail "実リポジトリのスキルのビルドが失敗した"
fi
