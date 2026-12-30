#!/usr/bin/env bash

set -euo pipefail

# 개별 apply 스크립트가 .profile이나 CLI를 쓰기 전에 실행 경로를 확인한다.
if [[ -z ${DOTFILES_TEST_ROOT:-} || "$HOME" != "$DOTFILES_TEST_ROOT/home" ||
      ${DOTFILES_TEST_ALLOW_SYSTEM_CHANGES:-} != true ]]; then
    echo "[test][error] run Linux apply through tests/run.sh with an isolated home" >&2
    exit 1
fi
if [[ $(uname -s) != Linux || $(id -u) == 0 ]]; then
    echo "[test][error] Linux apply requires a non-root Linux user" >&2
    exit 1
fi

# shellcheck source=tests/lib/chezmoi-test.sh
source "$(dirname "${BASH_SOURCE[0]}")/chezmoi-test.sh"

linux_apply_dotfiles() {
    local fixture_root="$1"
    local fake_bin="$fixture_root/bin"
    local tool
    local real_ruler
    local apply_log="$fixture_root/chezmoi-apply.log"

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
    for tool in claude codex copilot agy hermes kimi kiro-cli omp doppler codegraph uv; do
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
