#!/usr/bin/env bash

set -euo pipefail

test -L "$HOME/.skills"
test "$(readlink -f "$HOME/.skills")" = "$HOME/.ruler/skills"
test -d "$HOME/.claude/skills"
test ! -L "$HOME/.claude/skills"
test -d "$HOME/.agents/skills"
test ! -L "$HOME/.agents/skills"
test -d "$HOME/.kiro/skills"
test ! -L "$HOME/.kiro/skills"
test "$(readlink -f "$HOME/.claude/CLAUDE.md")" = "$HOME/AGENTS.md"
test "$(readlink -f "$HOME/.codex/AGENTS.md")" = "$HOME/AGENTS.md"
test "$(readlink -f "$HOME/.copilot/copilot-instructions.md")" = "$HOME/AGENTS.md"
test "$(readlink -f "$HOME/.kimi-code/AGENTS.md")" = "$HOME/AGENTS.md"
test "$(readlink -f "$HOME/.kiro/steering/AGENTS.md")" = "$HOME/AGENTS.md"
test "$(readlink -f "$HOME/.omp/agent/AGENTS.md")" = "$HOME/AGENTS.md"

for tool in .claude .agents .kiro; do
    for name in pstack okf-generate okf-consume knowledge-wiki pretty-mermaid; do
        diff -r "$HOME/.ruler/skills/$name" "$HOME/$tool/skills/$name"
    done
done
cmp "$HOME/.ruler/overrides/pstack/SKILL.md.replace" "$HOME/.ruler/skills/pstack/SKILL.md"
