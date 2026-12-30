#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../../.."

test "$(<.chezmoiroot)" = home

scripts=(install.sh .husky/commit-msg .husky/pre-commit .husky/pre-push)
while IFS= read -r -d '' file; do
    case "$file" in
        *.tmpl) continue ;;
        *.sh|*/bin/executable_*) scripts+=("$file") ;;
        *.zsh) zsh -n "$file" ;;
        *.json) jq empty "$file" ;;
    esac
done < <(find home .hooks .ruler/scripts -type f -print0)

for script in "${scripts[@]}"; do
    bash -n "$script"
done
if command -v shellcheck >/dev/null 2>&1; then
    shellcheck --severity=error "${scripts[@]}"
fi

for validator in .husky/*.cjs; do
    node --check "$validator"
done
for file in .claude/settings.json .codex/hooks.json .github/mcp.json; do
    jq -se 'length == 1 and (.[0] | type == "object")' "$file" >/dev/null
done
for file in .github/*.{yml,yaml} .github/workflows/*.{yml,yaml}; do
    [ -f "$file" ] || continue
    yq -e 'tag == "!!map"' "$file" >/dev/null
done

# 프로젝트, 홈, Docker의 Ruler 설치 버전을 맞춘다.
ruler_version="$(jq -er '.devDependencies["@intellectronica/ruler"]' package.json)"
jq -e --arg version "$ruler_version" '.packages["node_modules/@intellectronica/ruler"].version == $version' package-lock.json >/dev/null
for file in home/.chezmoiscripts/run_after_06-skills.sh.tmpl tests/linux/Dockerfile; do
    grep -Eq "@intellectronica/ruler@${ruler_version//./\\.}([[:space:]]|$)" "$file"
done
