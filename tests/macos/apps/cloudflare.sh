#!/usr/bin/env bash
set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"
test_home=$(mktemp -d)
trap 'rm -rf "$test_home"' EXIT
configure_chezmoi_test_home "$test_home"
mkdir -p "$test_home/bin" "$test_home/homebrew/bin"
printf '#!/bin/sh\nexit 0\n' > "$test_home/homebrew/bin/brew"
chmod +x "$test_home/homebrew/bin/brew"
cat > "$test_home/bin/npm" <<'EOF'
#!/bin/bash
set -eu
test "$*" = "install --global --prefix $HOME/.local cf@latest"
printf 'install\n' >> "$HOME/npm-calls"
mkdir -p "$HOME/.local/bin"
printf '#!/bin/sh\necho 1.0.0\n' > "$HOME/.local/bin/cloudflare"
chmod +x "$HOME/.local/bin/cloudflare"
ln -sf cloudflare "$HOME/.local/bin/cf"
EOF
chmod +x "$test_home/bin/npm"
run_chezmoi "$test_home" execute-template \
    < "$repo_dir/home/.chezmoiscripts/darwin/run_onchange_after_06-cloudflare.sh.tmpl" > "$test_home/install.sh"
for _attempt in 1 2; do
    HOME="$test_home" PATH="$test_home/bin:/usr/bin:/bin" bash "$test_home/install.sh"
done
test "$(wc -l < "$test_home/npm-calls" | tr -d ' ')" = 1
test "$("$test_home/.local/bin/cf" --version)" = 1.0.0

# cloudflare만 남아 있으면 다시 설치해 문서의 cf 명령을 복구한다.
rm "$test_home/.local/bin/cf"
HOME="$test_home" PATH="$test_home/bin:/usr/bin:/bin" bash "$test_home/install.sh"
test "$(wc -l < "$test_home/npm-calls" | tr -d ' ')" = 2
test "$("$test_home/.local/bin/cf" --version)" = 1.0.0

# 다른 프로그램의 cf가 먼저 검색되면 설치를 바꾸지 않고 충돌을 알린다.
rm "$test_home/.local/bin/cf"
printf '#!/bin/sh\necho other\n' > "$test_home/bin/cf"
chmod +x "$test_home/bin/cf"
HOME="$test_home" PATH="$test_home/bin:/usr/bin:/bin" bash "$test_home/install.sh" 2> "$test_home/conflict.log"
test "$(wc -l < "$test_home/npm-calls" | tr -d ' ')" = 2
grep -Fq "cf runs $test_home/bin/cf" "$test_home/conflict.log"
grep -Fq 'Use cloudflare' "$test_home/conflict.log"
