#!/usr/bin/env bash
set -euo pipefail

test -L "$HOME/.skills"
test "$(readlink -f "$HOME/.skills")" = "$HOME/.ruler/skills"
for link in .claude/CLAUDE.md .codex/AGENTS.md .copilot/copilot-instructions.md \
    .gemini/GEMINI.md .kimi-code/AGENTS.md .kiro/steering/AGENTS.md .omp/agent/AGENTS.md; do
    test "$(readlink -f "$HOME/$link")" = "$HOME/AGENTS.md"
done

for tool in .claude .agents .kiro; do
    test -d "$HOME/$tool/skills"
    test ! -L "$HOME/$tool/skills"
    for name in pstack okf-generate okf-consume knowledge-wiki pretty-mermaid; do
        diff -r "$HOME/.ruler/skills/$name" "$HOME/$tool/skills/$name"
    done
done
cmp "$HOME/.ruler/overrides/pstack/SKILL.md.replace" "$HOME/.ruler/skills/pstack/SKILL.md"
