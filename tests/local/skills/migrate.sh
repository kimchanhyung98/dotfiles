#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
migration="$repo_dir/home/.chezmoiscripts/run_once_before_00-ruler-migrate.sh.tmpl"
test_root=$(mktemp -d)
trap 'rm -rf "$test_root"' EXIT
test_home="$test_root/home"
mkdir -p "$test_home/.skills/personal" "$test_home/.claude" "$test_home/.agents" "$test_home/.kiro"
printf 'personal skill\n' > "$test_home/.skills/personal/SKILL.md"
for tool in .claude .agents .kiro; do
    ln -s ../.skills "$test_home/$tool/skills"
done
HOME="$test_home" bash "$migration"
grep -Fxq 'personal skill' "$test_home/.ruler/skills/personal/SKILL.md"
test ! -e "$test_home/.skills"
for tool in .claude .agents .kiro; do
    test ! -L "$test_home/$tool/skills"
    mkdir -p "$test_home/$tool/skills/native"
    printf 'native\n' > "$test_home/$tool/skills/native/SKILL.md"
done
ln -s .ruler/skills "$test_home/.skills"
HOME="$test_home" bash "$migration"
for tool in .claude .agents .kiro; do
    grep -Fxq native "$test_home/$tool/skills/native/SKILL.md"
done
grep -Fxq 'personal skill' "$test_home/.skills/personal/SKILL.md"

# 두 원본이 모두 있을 때 자동으로 병합하거나 덮어쓰지 않습니다.
conflict="$test_root/conflict"
mkdir -p "$conflict/.skills/personal" "$conflict/.ruler/skills/personal"
printf 'old\n' > "$conflict/.skills/personal/SKILL.md"
printf 'new\n' > "$conflict/.ruler/skills/personal/SKILL.md"
if HOME="$conflict" bash "$migration" > "$test_root/conflict.log" 2>&1; then
    echo '[test][error] 두 스킬 원본의 충돌을 허용했습니다.' >&2
    exit 1
fi
grep -Fxq old "$conflict/.skills/personal/SKILL.md"
grep -Fxq new "$conflict/.ruler/skills/personal/SKILL.md"
