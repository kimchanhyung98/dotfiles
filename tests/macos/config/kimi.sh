#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
configure_chezmoi_test_home "$test_home"
kimi_home="$test_home/.kimi-code"
mkdir -p "$kimi_home"
source_config="$kimi_home/config.toml"
run_chezmoi "$test_home" apply --include=files "$source_config"

grep -Fxq 'default_model = "kimi-code/k3.1-pro"' "$source_config"
grep -Fxq 'default_permission_mode = "auto"' "$source_config"
grep -Fxq 'pattern = "AgentSwarm"' "$source_config"
grep -Fxq 'telemetry = false' "$source_config"
grep -Fxq 'effort = "high"' "$source_config"
grep -Fxq 'max_attempts_per_step = 10' "$source_config"
! grep -q '^max_retries_per_step[[:space:]]*=' "$source_config"

kimi_bin="$(command -v kimi || true)"
[ -n "$kimi_bin" ] || kimi_bin="$HOME/.kimi-code/bin/kimi"
test -x "$kimi_bin"

KIMI_CODE_HOME="$kimi_home" "$kimi_bin" doctor 2>&1 | tee "$test_home/doctor.log"
! grep -Fq 'max_retries_per_step' "$test_home/doctor.log"
