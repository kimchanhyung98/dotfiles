#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/linux-apply.sh
source "$tests_root/lib/linux-apply.sh"

fixture_root="$(mktemp -d)"
trap 'rm -rf "$fixture_root"' EXIT
printf '\nexport EDITOR="vim"' >> "$HOME/.profile"
linux_apply_dotfiles "$fixture_root"

test -f "$HOME/.zshrc"
test -f "$HOME/.gitconfig"
test -x "$HOME/.local/bin/dotfiles-doctor"
test "$(grep -Fxc 'export EDITOR="vim"' "$HOME/.profile")" -eq 1
test "$(grep -Fxc 'export VISUAL="vim"' "$HOME/.profile")" -eq 1
test "$(getent passwd "$(id -un)" | cut -d: -f7)" = "$(command -v zsh)"
test -r /etc/localtime
test "$(readlink -f /etc/localtime)" = "/usr/share/zoneinfo/Asia/Seoul"

# CodeGraph 설치 실패는 경고로 끝나고, 다시 실행하면 사용자 경로에 설치한다.
ai_home="$fixture_root/ai"
ai_bin="$ai_home/.local/bin"
mkdir -p "$ai_bin"
for tool in claude codex copilot agy hermes kimi kiro-cli omp; do
    ln -s /usr/bin/true "$ai_bin/$tool"
done
ln -s /bin/mkdir "$ai_bin/mkdir"
ln -s /usr/bin/grep "$ai_bin/grep"
cat > "$ai_bin/npm" <<'EOF'
#!/bin/bash
set -eu
echo "$*" >> "$HOME/npm.log"
if [ -e "$HOME/deny" ]; then exit 1; fi
/bin/ln -s /usr/bin/true "$HOME/.local/bin/codegraph"
EOF
chmod +x "$ai_bin/npm"
chezmoi execute-template < "$chezmoi_source_dir/.chezmoiscripts/linux/run_once_04-ai-tools.sh.tmpl" > "$ai_home/install.sh"
run_ai_installer() {
    HOME="$ai_home" TMPDIR="$ai_home" PATH="$ai_bin" /bin/bash "$ai_home/install.sh" > "$ai_home/install.log"
}
touch "$ai_home/deny"
run_ai_installer
grep -Fq '[ai-tools][warning] CodeGraph install failed' "$ai_home/install.log"
rm "$ai_home/deny"
run_ai_installer
test -x "$ai_bin/codegraph"
run_ai_installer
test "$(grep -Fc -- "--prefix $ai_home/.local @colbymchenry/codegraph@latest" "$ai_home/npm.log")" -eq 2
