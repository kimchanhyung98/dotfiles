#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
configure_chezmoi_test_home "$test_home"
managed="$(run_chezmoi "$test_home" managed --include=all)"
run_chezmoi "$test_home" apply --exclude=scripts,externals --refresh-externals=never
for target in \
    .kimi-code/config.toml \
    .omp/agent/config.yml \
    .kiro/agents/yolo.json \
    .kiro/settings/cli.json \
    .ruler/ruler.toml \
    .local/bin/skills-sync; do
    grep -Fxq "$target" <<<"$managed"
done

test -L "$test_home/.skills"
test "$(readlink "$test_home/.skills")" = .ruler/skills
