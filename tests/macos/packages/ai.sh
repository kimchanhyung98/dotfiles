#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
configure_chezmoi_test_home "$test_home"
for script in 10-ai-core 11-ai-claude; do
    run_chezmoi "$test_home" execute-template \
        < "$repo_dir/home/.chezmoiscripts/darwin/run_once_$script.sh.tmpl" > "$test_home/$script"
done

# 다운로드 명령 없이 필요한 도구만 제공한다.
brew_bin="$test_home/homebrew/bin"
user_bin="$test_home/.local/bin"
mkdir -p "$brew_bin" "$user_bin" "$test_home/.claude/local/bin" "$test_home/system"
ln -s /usr/bin/grep "$test_home/system/grep"
ln -s /usr/bin/mktemp "$test_home/system/mktemp"
ln -s /bin/rm "$test_home/system/rm"
ln -s /usr/bin/false "$test_home/system/curl"
# 호스트의 /usr/local/bin은 제외하고 대화형 셸에만 Bun을 둔다.
run_chezmoi "$test_home" execute-template < "$repo_dir/home/.chezmoiscripts/darwin/run_05-runtime.sh.tmpl" |
    sed 's|:/usr/local/bin:|:|' > "$test_home/runtime"
ln -s /usr/bin/true "$user_bin/bun"
ln -s bun "$user_bin/bunx"
env -i HOME="$test_home" PATH="$user_bin:$test_home/system" /bin/bash "$test_home/runtime" 2>"$test_home/error"
grep -Fq '[runtime][warning]' "$test_home/error"
mkdir -p "$test_home/.bun/bin"
mv "$user_bin/bun" "$user_bin/bunx" "$test_home/.bun/bin/"
env -i HOME="$test_home" PATH="$test_home/system" /bin/bash "$test_home/runtime" 2>"$test_home/error"
test ! -s "$test_home/error"
ln -s "$(command -v jq)" "$brew_bin/jq"
ln -s /usr/bin/false "$brew_bin/npm"
ln -s /usr/bin/true "$brew_bin/codegraph"
for tool in codex agy hermes kimi kiro-cli omp; do
    ln -s /usr/bin/true "$user_bin/$tool"
done
cat > "$user_bin/claude" <<'EOF'
#!/bin/bash
if [[ "$*" == "mcp add-json codegraph --scope user "* ]]; then
    printf '%s\n' "$6" > "$HOME/mcp.json"
fi
EOF
chmod +x "$user_bin/claude"

check_installers() {
    local initial_path="$1"
    # 두 단계는 별도 프로세스이므로 첫 설치 단계에서 설정한 PATH를 물려받지 않는다.
    env -i HOME="$test_home" PATH="$initial_path" /bin/bash "$test_home/10-ai-core" > "$test_home/core.log"
    grep -Fq '[ai-core][codegraph] already installed' "$test_home/core.log"
    env -i HOME="$test_home" PATH="$initial_path" /bin/bash "$test_home/11-ai-claude"
    jq -e '.command == "codegraph" and .args == ["serve", "--mcp"]' "$test_home/mcp.json" >/dev/null
    rm "$test_home/mcp.json"
}

check_installers "$test_home/system"
mv "$user_bin/claude" "$test_home/.claude/local/bin/claude"
check_installers "$brew_bin:$test_home/system"
