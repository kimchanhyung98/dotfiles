#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
configure_chezmoi_test_home "$test_home"
codex_config="$test_home/.codex/config.toml"
mkdir -p "$test_home/.codex"

run_chezmoi "$test_home" apply --include=files "$codex_config"
cp "$codex_config" "$test_home/fresh.toml"

run_chezmoi "$test_home" execute-template --with-stdin \
    '{{ fromToml .chezmoi.stdin | toJson }}' < "$codex_config" \
    | jq -e '
        .model == "gpt-6.3-astra" and
        .projects == {} and
        .model_reasoning_effort == "xhigh" and
        .plan_mode_reasoning_effort == "ultra" and
        .default_permissions == ":danger-full-access" and
        .approval_policy == "on-request" and
        .allow_login_shell == false and
        (has("sandbox_mode") | not) and
        (has("sandbox_workspace_write") | not) and
        (has("cli_auth_credentials_store") | not) and
        .web_search == "live" and
        .agents.max_concurrent_threads_per_session == 12 and
        .agents.max_depth == 2 and
        (.agents | has("max_threads") | not) and
        .features.context_management.experimental_mode == true and
        .features.prevent_idle_sleep == true and
        .features.memories == true and
        .features.hooks == true and
        .features.code_mode.enabled == false and
        (.features.network_proxy // false) == false and
        .memories.generate_memories == true and
        .memories.use_memories == true and
        .tui.resume_cwd == "session" and
        .tui.notifications == false and
        .shell_environment_policy == {
            inherit: "all",
            ignore_default_excludes: false,
            set: {},
            experimental_use_profile: false,
            filters: {"AWS_*": "exclude", "AZURE_*": "exclude"}
        } and
        .apps._default.destructive_enabled == false and
        .apps._default.approvals_reviewer == "auto_review" and
        .apps._default.default_tools_approval_mode == "writes"
    ' >/dev/null

# Keep the official sample, including unused examples, as the comparison baseline.
grep -Fxq '# Core Model Selection' "$codex_config"
grep -Fxq '# max_context_tokens = 2000' "$codex_config"
grep -Fxq '# cli_auth_credentials_store = "auto"' "$codex_config"
grep -Fxq '# Canonical case-insensitive filters. "include" entries create an allowlist.' "$codex_config"
grep -Fxq '# [mcp_servers.github.oauth]' "$codex_config"
grep -Fxq '# OpenTelemetry (OTEL) - disabled by default' "$codex_config"

run_chezmoi "$test_home" apply --include=files "$codex_config"
cmp "$test_home/fresh.toml" "$codex_config"

# 기존 신뢰 결정만 유지하고 나머지 설정은 저장소 원본으로 되돌린다.
cat > "$codex_config" <<'EOF'
model = "local"
[projects."/tmp/one.with spaces"]
trust_level = "trusted"
extra = true
[projects."/tmp/two"]
trust_level = "untrusted"
[projects."/tmp/other"]
extra = true
[hooks.state.example]
enabled = true
EOF
cp "$codex_config" "$test_home/linked.toml"
run_chezmoi "$test_home" apply --force --include=files "$codex_config"
run_chezmoi "$test_home" execute-template --with-stdin \
    '{{ fromToml .chezmoi.stdin | toJson }}' < "$codex_config" \
    | jq -e '
        .model == "gpt-6.3-astra" and (has("hooks") | not) and
        .projects == {
            "/tmp/one.with spaces": {trust_level: "trusted"},
            "/tmp/two": {trust_level: "untrusted"}
        }
    ' >/dev/null
run_chezmoi "$test_home" verify "$codex_config"

# 심볼릭 링크에서도 같은 신뢰 기록을 읽고 링크 대상은 수정하지 않는다.
mv "$codex_config" "$test_home/expected.toml"
ln -s ../linked.toml "$codex_config"
run_chezmoi "$test_home" apply --force --include=files "$codex_config"
test ! -L "$codex_config"
cmp "$test_home/expected.toml" "$codex_config"
grep -Fxq 'model = "local"' "$test_home/linked.toml"

expect_apply_failure() {
    if run_chezmoi "$test_home" apply --force --include=files "$codex_config" 2>"$test_home/apply.log"; then
        echo 'invalid Codex config was accepted' >&2
        exit 1
    fi
    grep -Fq '.codex/config.toml' "$test_home/apply.log"
}

# 신뢰 기록을 파싱할 수 없으면 강제 적용도 기존 파일을 보존해야 한다.
printf '\n[projects\n' >> "$codex_config"
cp "$codex_config" "$test_home/invalid.toml"
expect_apply_failure
cmp "$test_home/invalid.toml" "$codex_config"

# 잘못된 TOML, 없는 파일, 디렉터리를 가리키는 링크는 교체하지 않는다.
for target in ../invalid.toml ../missing.toml ../.codex; do
    unlink "$codex_config"
    ln -s "$target" "$codex_config"
    expect_apply_failure
    test "$(readlink "$codex_config")" = "$target"
done
