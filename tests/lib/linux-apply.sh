#!/usr/bin/env bash

set -euo pipefail

# shellcheck source=tests/lib/chezmoi-test.sh
source "$(dirname "${BASH_SOURCE[0]}")/chezmoi-test.sh"

linux_apply_dotfiles() {
    local fixture_root="$1"
    local fake_bin="$fixture_root/bin"
    local tool
    local real_ruler
    local apply_log="$fixture_root/chezmoi-apply.log"

    chezmoi_source_dir="${CHEZMOI_TEST_SOURCE_DIR:-$(chezmoi source-path)}"
    configure_chezmoi_test_home "$HOME"

    mkdir -p "$fake_bin" "$HOME/.local/bin"
    # shellcheck source=tests/fixtures/skills-remote.sh
    source "$tests_root/fixtures/skills-remote.sh"
    configure_skills_remotes "$fixture_root/skills-repo" "$chezmoi_source_dir/dot_ruler/scripts/skills.yaml"
    if [[ -x $repo_dir/node_modules/.bin/ruler ]]; then
        real_ruler="$repo_dir/node_modules/.bin/ruler"
    else
        real_ruler=$(command -v ruler)
    fi
    ln -s "$real_ruler" "$fake_bin/ruler"

    # 환경 준비 명령은 격리 테스트에서 기록하고 설치 네트워크는 사용하지 않습니다.
    cat > "$HOME/.local/bin/uv" <<'EOF_UV'
#!/bin/bash
set -euo pipefail
if [[ ${1:-} == venv ]]; then
    mkdir -p "$2/bin"
    printf '#!/bin/sh\nexit 0\n' > "$2/bin/python"
    chmod +x "$2/bin/python"
fi
EOF_UV
    chmod +x "$HOME/.local/bin/uv"

    cat > "$fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

output=""
url=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        --output)
            output="$2"
            shift 2
            ;;
        http://* | https://*)
            url="$1"
            shift
            ;;
        *)
            shift
            ;;
    esac
done

case "$url" in
    */repos\?*) printf '[]\n' > "$output" ;;
    */users/*) printf '{"type":"User","login":"TestUser"}\n' > "$output" ;;
    *) exit 1 ;;
esac
printf '200'
EOF
    cat > "$fake_bin/ssh-keyscan" <<'EOF'
#!/usr/bin/env sh
exit 1
EOF
    chmod +x "$fake_bin/curl" "$fake_bin/ssh-keyscan"

    cat > "$HOME/.local/bin/dotfiles-test-tool" <<'EOF'
#!/usr/bin/env sh
case "${1:-}" in
    me) exit 0 ;;
    --version) printf 'test tool 1.0\n' ;;
esac
exit 0
EOF
    chmod +x "$HOME/.local/bin/dotfiles-test-tool"
    for tool in claude codex copilot agy hermes kimi kiro-cli omp doppler codegraph; do
        ln -sf dotfiles-test-tool "$HOME/.local/bin/$tool"
    done

    if ! PATH="$fake_bin:$HOME/.local/bin:$PATH" \
            chezmoi apply --exclude=externals --force --verbose >"$apply_log" 2>&1; then
        tail -100 "$apply_log" >&2
        return 1
    fi

    if ! chezmoi verify --exclude=scripts,externals; then
        echo "chezmoi verify failed after apply" >&2
        return 1
    fi
}
