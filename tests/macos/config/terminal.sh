#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
configure_chezmoi_test_home "$test_home"

# 기존 바이트 제한을 함께 설정하면 줄 수보다 먼저 잘릴 수 있다.
ghostty="$(run_chezmoi "$test_home" cat "$test_home/.config/ghostty/config")"
test "$(grep '^scrollback-limit' <<< "$ghostty")" = 'scrollback-limit-lines = 10000'

run_chezmoi "$test_home" cat "$test_home/.config/cmux/cmux.json" | jq -e '
    type == "object"
    and .schemaVersion == 1
    and .automation.socketControlMode == "allowAll"
    and .automation.claudeCodeIntegration == true
    and .automation.workspaceAutoNaming == true
    and .automation.autoNamingAgent == "claude"
    and .terminal.agentHibernation.enabled == true
' >/dev/null
