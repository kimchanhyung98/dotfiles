#!/usr/bin/env bash

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
ruler="$repo_dir/node_modules/.bin/ruler"
if [ ! -x "$ruler" ]; then
    echo '[test][error] Ruler가 없습니다. 먼저 npm ci를 실행하세요.' >&2
    exit 1
fi

test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT
project="$test_root/project"
targets=(.claude .agents .kiro)
git init --quiet "$project"
mkdir -p "$project/.codex" "$test_root/home"
for target in "${targets[@]}"; do
    mkdir -p "$project/$target/skills/personal"
done
mkdir -p "$project/.ruler/skills"
cp "$repo_dir/.ruler/"{AGENTS.md,ruler.toml} "$project/.ruler/"
mkdir -p "$project/.ruler/skills/fixture-skill"
printf '%s\n' '---' 'name: fixture-skill' 'description: fixture' '---' 'local fixture' > "$project/.ruler/skills/fixture-skill/SKILL.md"
cp "$repo_dir/package.json" "$project/"
ln -s "$repo_dir/node_modules" "$project/node_modules"
printf 'model = "test-preserve"\n' > "$project/.codex/config.toml"
printf '{"test":"preserve"}\n' > "$project/.claude/settings.json"
printf '{"mcpServers":{}}\n' > "$project/.mcp.json"
cp "$repo_dir/.gitignore" "$project/.gitignore"
printf 'local-ignore\n' >> "$project/.gitignore"
for target in "${targets[@]}"; do
    printf 'personal skill\n' > "$project/$target/skills/personal/SKILL.md"
done

# 원본과 이름이 같아도 기존 비관리 스킬은 보존
mkdir -p "$project/.ruler/skills/personal"
printf '%s\n' '---' 'name: personal' 'description: fixture' '---' 'source collision' > "$project/.ruler/skills/personal/SKILL.md"

run_ruler() {
    local script="ruler:apply"
    case "${1:-}" in
        --dry-run) script="ruler:preview"; shift ;;
    esac
    (cd "$project" && HOME="$test_root/home" XDG_CACHE_HOME="$test_root/cache" \
        XDG_CONFIG_HOME="$test_root/config" XDG_DATA_HOME="$test_root/data" XDG_STATE_HOME="$test_root/state" \
        npm run --silent "$script" -- "$@") > "$test_root/ruler.log" 2>&1 || {
        cat "$test_root/ruler.log" >&2
        return 1
    }
}

for index in {1..20}; do
    mkdir -p "$project/.ruler/skills/local-$index"
    printf '%s\n' '---' "name: local-$index" 'description: fixture' '---' "local $index" > "$project/.ruler/skills/local-$index/SKILL.md"
done
export GIT_ALLOW_PROTOCOL=file

cp -R "$project" "$test_root/before"
run_ruler --dry-run
diff -r "$test_root/before" "$project"
run_ruler
for file in AGENTS.md CLAUDE.md .kiro/steering/ruler_kiro_instructions.md; do
    sed -n '/^# AGENTS.md$/,$p' "$project/$file" > "$test_root/instructions.md"
    cmp "$project/.ruler/AGENTS.md" "$test_root/instructions.md"
done
grep -Fxq 'local-ignore' "$project/.gitignore"
git -C "$project" check-ignore -q local-ignore
for file in .ruler/AGENTS.md .gitignore; do
    if git -C "$project" check-ignore -q "$file"; then
        echo "[test][error] $file 파일이 Git에서 제외되었습니다." >&2
        exit 1
    else
        test "$?" -eq 1
    fi
done
for file in .codex/config.toml .claude/settings.json .mcp.json .gitignore; do
    cmp "$test_root/before/$file" "$project/$file"
done
for target in "${targets[@]}"; do
    test ! -L "$project/$target/skills"
    cmp "$project/.ruler/skills/fixture-skill/SKILL.md" \
        "$project/$target/skills/fixture-skill/SKILL.md"
    grep -Fxq 'personal skill' "$project/$target/skills/personal/SKILL.md"
    git -C "$project" check-ignore -q "$target/skills/fixture-skill/SKILL.md"
done
for index in {1..20}; do
    for target in "${targets[@]}"; do
        cmp "$project/.ruler/skills/local-$index/SKILL.md" "$project/$target/skills/local-$index/SKILL.md"
    done
done
if grep -Fq 'name: fixture-skill' "$project/AGENTS.md"; then
    echo '[test][error] 스킬 본문이 프로젝트 지침에 포함되었습니다.' >&2
    exit 1
fi
test ! -e "$project/.codex/agents"
test ! -e "$project/.claude/agents"

cp -R "$project" "$test_root/applied"
run_ruler
diff -r "$test_root/applied" "$project"

bundle="$project/.ruler/skills/bundle"
mkdir -p "$bundle/alpha/scripts" "$bundle/beta"
printf '%s\n' '---' 'name: alpha' 'description: fixture' '---' '../beta/SKILL.md' > "$bundle/alpha/SKILL.md"
printf '%s\n' '---' 'name: beta' 'description: fixture' '---' 'beta fixture' > "$bundle/beta/SKILL.md"
printf '#!/bin/sh\nprintf "fixture\\n"\n' > "$bundle/alpha/scripts/check.sh"
chmod +x "$bundle/alpha/scripts/check.sh"
printf 'license fixture\n' > "$bundle/LICENSE"
printf 'stale fixture\n' > "$bundle/alpha/stale.txt"
run_ruler
for target in "${targets[@]}"; do
    diff -r "$bundle" "$project/$target/skills/bundle"
    test -x "$project/$target/skills/bundle/alpha/scripts/check.sh"
    test -f "$project/$target/skills/bundle/alpha/../beta/SKILL.md"
done

rm "$bundle/alpha/stale.txt"
rm -r "$bundle/beta"
printf '\nupdated fixture\n' >> "$bundle/alpha/SKILL.md"
run_ruler
for target in "${targets[@]}"; do
    diff -r "$bundle" "$project/$target/skills/bundle"
    test ! -e "$project/$target/skills/bundle/alpha/stale.txt"
    test ! -e "$project/$target/skills/bundle/beta"
done

rm -r "$bundle"
run_ruler
for target in "${targets[@]}"; do
    test ! -e "$project/$target/skills/bundle"
    test -f "$project/$target/skills/fixture-skill/SKILL.md"
done

rm -r "$project/.ruler/skills"
run_ruler --no-skills
for target in "${targets[@]}"; do
    test ! -e "$project/$target/skills/fixture-skill"
    grep -Fxq 'personal skill' "$project/$target/skills/personal/SKILL.md"
done
cmp "$test_root/before/.gitignore" "$project/.gitignore"
test -z "$(find "$project" -name '*.bak' -print)"
