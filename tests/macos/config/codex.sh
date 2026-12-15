#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
configure_chezmoi_test_home "$test_home"
codex_home="$test_home/.codex"
mkdir -p "$codex_home"
run_chezmoi "$test_home" apply --include=files "$codex_home/config.toml"
test "$(stat -f '%Lp' "$codex_home/config.toml")" = 600
run_chezmoi "$test_home" verify "$codex_home/config.toml"

cd "$test_home"
env HOME="$test_home" CODEX_HOME="$codex_home" codex app-server --strict-config --print-startup-config
