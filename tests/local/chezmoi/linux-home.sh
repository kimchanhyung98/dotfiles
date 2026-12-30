#!/usr/bin/env bash
set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
export HOME="$fixture/caller" CHEZMOI_TEST_SOURCE_DIR="$fixture/source"
export XDG_CONFIG_HOME="$HOME/.config"
unset DOTFILES_TEST_ROOT DOTFILES_TEST_ALLOW_SYSTEM_CHANGES
mkdir -p "$HOME" "$fixture"/{lib,linux,codespaces,linux-common/chezmoi}

# 실제 설치 대신 임시 홈과 정리 결과만 확인한다.
cp "$tests_root/run.sh" "$fixture/"
cp "$tests_root/lib/test-case-env.sh" "$fixture/lib/"
cat > "$fixture/linux-common/chezmoi/home.sh" <<'EOF'
set -eu
test "$HOME" = "$DOTFILES_TEST_ROOT/home"
test "$XDG_CONFIG_HOME" = "$HOME/.config"
echo "$DOTFILES_TEST_ROOT" > "$RESULT"
EOF

for suite in linux codespaces; do
    if DOTFILES_TEST_ALLOW_SYSTEM_CHANGES=true bash "$tests_root/$suite/chezmoi/apply.sh" >"$fixture/log" 2>&1; then
        exit 1
    fi
    grep -Fq 'tests/run.sh' "$fixture/log"

    export RESULT="$fixture/$suite.result"
    if bash "$fixture/run.sh" "$suite" >/dev/null 2>&1; then exit 1; fi
    DOTFILES_TEST_ALLOW_SYSTEM_CHANGES=true bash "$fixture/run.sh" "$suite"
    test -s "$RESULT"
    test ! -e "$(<"$RESULT")"
done
