#!/usr/bin/env bash
set -euo pipefail

root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
export HOME="$root/home" PATH="$root/bin:$PATH"
mkdir -p "$root/bin" "$HOME/.local/bin"
printf 'installed\n' > "$HOME/.local/bin/yq"

# 잘못된 다운로드가 기존 yq를 덮어쓰거나 임시 파일로 남지 않아야 한다.
cat > "$root/bin/curl" <<'EOF'
#!/bin/bash
set -eu
test "$3" = -o
printf 'incomplete download\n' > "$4"
EOF
chmod +x "$root/bin/curl"
if bash "$CHEZMOI_TEST_SOURCE_DIR/.chezmoitemplates/install-linux-yq.sh" > "$root/log" 2>&1; then
    echo 'accepted an invalid yq download' >&2
    exit 1
fi
grep -Fq 'yq SHA-256 verification failed' "$root/log"
grep -Fxq installed "$HOME/.local/bin/yq"
test -z "$(find "$HOME/.local/bin" -name '.yq.*' -print)"
