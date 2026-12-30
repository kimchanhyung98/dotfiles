#!/usr/bin/env bash

set -euo pipefail

scripts="${CHEZMOI_TEST_SOURCE_DIR:-$HOME/.local/share/chezmoi}/.chezmoiscripts"
rendered="$(mktemp)"
trap 'rm -f "$rendered"' EXIT

shopt -s nullglob
templates=("$scripts"/*.sh.tmpl "$scripts"/linux/*.sh.tmpl)
test "${#templates[@]}" -gt 0
for script in "${templates[@]}"; do
    chezmoi execute-template < "$script" > "$rendered"
    bash -n "$rendered"
    shellcheck -s bash -S warning "$rendered"
done
