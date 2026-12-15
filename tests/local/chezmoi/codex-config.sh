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

run_chezmoi "$test_home" apply --include=files "$codex_config"
cmp "$test_home/fresh.toml" "$codex_config"

# 기존 신뢰 결정만 유지하고 나머지 설정은 저장소 원본으로 되돌린다.
cat > "$test_home/local.toml" <<'EOF'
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
[hooks.state.invalid]
trusted_hash = "invalid"
[hooks.state."/tmp/one.with spaces/.codex/hooks.json:stop:0:0"]
trusted_hash = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
enabled = false
extra = true
[hooks.state."/tmp/two/.codex/hooks.json:stop:0:0"]
trusted_hash = "sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
EOF
cp "$test_home/local.toml" "$codex_config"
run_chezmoi "$test_home" apply --force --include=files "$codex_config"
for file in "$test_home/fresh.toml" "$codex_config"; do
    run_chezmoi "$test_home" execute-template --with-stdin \
        '{{ fromToml .chezmoi.stdin | toJson }}' < "$file"
done | jq -es '
    .[1] == (.[0] | .projects = {
        "/tmp/one.with spaces": {trust_level: "trusted"},
        "/tmp/two": {trust_level: "untrusted"}
    } | .hooks.state = {
        "/tmp/one.with spaces/.codex/hooks.json:stop:0:0": {trusted_hash: ("sha256:" + ("a" * 64)), enabled: false},
        "/tmp/two/.codex/hooks.json:stop:0:0": {trusted_hash: ("sha256:" + ("b" * 64))}
    })
' >/dev/null
run_chezmoi "$test_home" verify "$codex_config"

# 심볼릭 링크에서도 같은 신뢰 기록을 읽고 링크 대상은 수정하지 않는다.
mv "$codex_config" "$test_home/expected.toml"
cp "$test_home/local.toml" "$test_home/linked.toml"
ln -s ../linked.toml "$codex_config"
run_chezmoi "$test_home" apply --force --include=files "$codex_config"
test ! -L "$codex_config"
cmp "$test_home/expected.toml" "$codex_config"
cmp "$test_home/local.toml" "$test_home/linked.toml"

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
