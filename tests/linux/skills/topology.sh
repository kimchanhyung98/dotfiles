#!/usr/bin/env bash

set -euo pipefail

test -L "$HOME/.skills"
test "$(readlink -f "$HOME/.skills")" = "$HOME/.ruler/skills"

for name in pstack okf-generate okf-consume; do
    test -d "$HOME/.ruler/skills/$name"
done
test ! -e "$HOME/.ruler/skills/pstack/SKILL.md"
