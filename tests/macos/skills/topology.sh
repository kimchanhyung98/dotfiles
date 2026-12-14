#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
configure_chezmoi_test_home "$test_home"
managed="$(run_chezmoi "$test_home" managed --include=all)"
mkdir -p "$test_home/.codex/skills/.system"
touch "$test_home/.codex/skills/.system/SKILL.md"
run_chezmoi "$test_home" apply --exclude=scripts,externals --refresh-externals=never
test -f "$test_home/.codex/skills/.system/SKILL.md"
HOME="$test_home" "$repo_dir/node_modules/.bin/ruler" apply --local-only --project-root "$test_home"

for file in .ruler/AGENTS.md AGENTS.ko.md; do
    grep -Fxq "$file" <<<"$managed"
    run_chezmoi "$test_home" cat "$test_home/$file" > "$test_home/expected-instructions"
    cmp "$test_home/expected-instructions" "$test_home/$file"
done
for instruction in \
    .claude/CLAUDE.md \
    .codex/AGENTS.md \
    .copilot/copilot-instructions.md \
    .gemini/GEMINI.md \
    .kimi-code/AGENTS.md \
    .kiro/steering/AGENTS.md \
    .omp/agent/AGENTS.md; do
    test -L "$test_home/$instruction"
    test "$(readlink -f "$test_home/$instruction")" = "$(readlink -f "$test_home/AGENTS.md")"
done

for target in \
    .claude/CLAUDE.md \
    .codex/AGENTS.md \
    .copilot/copilot-instructions.md \
    .kimi-code/AGENTS.md \
    .kimi-code/config.toml \
    .omp/agent/AGENTS.md \
    .omp/agent/config.yml \
    .kiro/agents/yolo.json \
    .kiro/settings/cli.json \
    .kiro/steering/AGENTS.md \
    .local/bin/skills-sync; do
    grep -Fxq "$target" <<<"$managed"
done

test -L "$test_home/.skills"
test "$(readlink "$test_home/.skills")" = .ruler/skills
