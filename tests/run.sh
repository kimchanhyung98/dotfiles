#!/usr/bin/env bash

set -u

if [ "$#" -ne 1 ]; then
    echo "usage: tests/run.sh <environment>" >&2
    exit 2
fi

# Git 훅의 저장소 경로가 임시 테스트 저장소에 적용되지 않도록 해제합니다.
while IFS= read -r git_variable; do
    unset "$git_variable"
done < <(git rev-parse --local-env-vars)

environment="$1"
tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
test_dirs=("$tests_root/$environment")
test_case_env="$tests_root/lib/test-case-env.sh"

case "$environment" in
    linux|codespaces)
        if [ "${DOTFILES_TEST_ALLOW_SYSTEM_CHANGES:-}" != true ]; then
            echo "[test][error] Linux apply can install packages and change system settings. Set DOTFILES_TEST_ALLOW_SYSTEM_CHANGES=true only on a disposable test host." >&2
            exit 1
        fi
        # 적용이 끝난 뒤 같은 임시 홈에서 공통 검사를 실행한다.
        test_dirs+=("$tests_root/linux-common")
        test_root="$(mktemp -d)" || exit 1
        trap 'rm -rf "$test_root"' EXIT
        export DOTFILES_TEST_ROOT="$test_root"
        export HOME="$test_root/home"
        export XDG_CONFIG_HOME="$HOME/.config" XDG_CACHE_HOME="$HOME/.cache"
        export XDG_DATA_HOME="$HOME/.local/share" XDG_STATE_HOME="$HOME/.local/state"
        export XDG_RUNTIME_DIR="$test_root/run"
        export CHEZMOI_TEST_SOURCE_DIR="${CHEZMOI_TEST_SOURCE_DIR:-$tests_root/../home}"
        mkdir -m 700 "$HOME" "$XDG_RUNTIME_DIR" || exit 1
        ;;
esac

for dir in "${test_dirs[@]}"; do
    if [ ! -d "$dir" ]; then
        echo "[test][error] missing test directory: $dir" >&2
        exit 2
    fi
done

passed=0
failed=0

while IFS= read -r test_file; do
    test_name="${test_file#"$tests_root/"}"
    echo "[test] $test_name"
    if DOTFILES_TEST_CASE="$test_name" BASH_ENV="$test_case_env" bash "$test_file"; then
        echo "[test][pass] $test_name"
        passed=$((passed + 1))
    else
        echo "[test][fail] $test_name" >&2
        failed=$((failed + 1))
    fi
done < <(
    for dir in "${test_dirs[@]}"; do
        find "$dir" -mindepth 2 -type f -name '*.sh' | LC_ALL=C sort
    done
)

if [ "$passed" -eq 0 ] && [ "$failed" -eq 0 ]; then
    echo "[test][error] no test cases found for: $environment" >&2
    exit 1
fi

echo "[test] $environment: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
