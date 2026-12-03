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
environment_root="$tests_root/$environment"
test_case_env="$tests_root/lib/test-case-env.sh"

if [ ! -d "$environment_root" ]; then
    echo "[test][error] unknown environment: $environment" >&2
    exit 2
fi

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
done < <(find "$environment_root" -mindepth 2 -type f -name '*.sh' | LC_ALL=C sort)

if [ "$passed" -eq 0 ] && [ "$failed" -eq 0 ]; then
    echo "[test][error] no test cases found for: $environment" >&2
    exit 1
fi

echo "[test] $environment: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
