#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
migration="$repo_dir/home/.chezmoiscripts/run_once_before_00-ruler-migrate.sh.tmpl"
test_root=$(mktemp -d)
trap 'rm -rf "$test_root"' EXIT
test_home="$test_root/home"
mkdir -p "$test_home/.skills/old" "$test_home/.ruler/skills/current" "$test_home/other-skills"
printf 'old skill\n' > "$test_home/.skills/old/SKILL.md"
printf 'current skill\n' > "$test_home/.ruler/skills/current/SKILL.md"
printf 'other skill\n' > "$test_home/other-skills/SKILL.md"
printf 'legacy instructions\n' > "$test_home/AGENTS.md"
printf 'current instructions\n' > "$test_home/.ruler/AGENTS.md"
for tool in .claude .agents .codex .kiro; do
    mkdir -p "$test_home/$tool"
    ln -s ../.skills "$test_home/$tool/skills"
done
ln -sfn ../other-skills "$test_home/.agents/skills"
HOME="$test_home" bash "$migration"
test ! -e "$test_home/.skills"
test ! -L "$test_home/.skills"
test ! -e "$test_home/.ruler/skills/old"
grep -Fxq 'current skill' "$test_home/.ruler/skills/current/SKILL.md"
grep -Fxq 'other skill' "$test_home/other-skills/SKILL.md"
grep -Fxq 'legacy instructions' "$test_home/AGENTS.md"
grep -Fxq 'current instructions' "$test_home/.ruler/AGENTS.md"
for tool in .claude .agents .codex .kiro; do
    test ! -L "$test_home/$tool/skills"
    mkdir -p "$test_home/$tool/skills/native"
    printf 'native\n' > "$test_home/$tool/skills/native/SKILL.md"
done

# 재실행은 링크 대상과 도구별 실제 디렉터리를 삭제하지 않습니다.
ln -s .ruler/skills "$test_home/.skills"
HOME="$test_home" bash "$migration"
HOME="$test_home" bash "$migration"
test ! -L "$test_home/.skills"
grep -Fxq 'current skill' "$test_home/.ruler/skills/current/SKILL.md"
for tool in .claude .agents .codex .kiro; do
    grep -Fxq native "$test_home/$tool/skills/native/SKILL.md"
done
