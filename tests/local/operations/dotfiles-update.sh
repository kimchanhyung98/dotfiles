#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
updater="$repo_dir/home/dot_local/bin/executable_dotfiles-update"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
export HOME="$root/home" XDG_CONFIG_HOME="$root/config"
export XDG_DATA_HOME="$root/data" XDG_STATE_HOME="$root/state"
export GIT_AUTHOR_NAME=test GIT_COMMITTER_NAME=test
export GIT_AUTHOR_EMAIL=test@example.invalid GIT_COMMITTER_EMAIL=test@example.invalid
origin="$root/origin"
clone="$XDG_DATA_HOME/chezmoi"
output="$root/output"
mkdir -p "$HOME" "$root/bin" "$origin/home/.chezmoiscripts" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"

# 실제 저장소와 같은 구조의 로컬 원격과 배포용 클론을 만든다.
git init -q -b main "$origin"
cp "$repo_dir"/.chezmoi{root,version} "$origin/"
echo '*.tmp' > "$origin/.gitignore"
echo initial > "$origin/home/tracked.txt"
cat > "$origin/home/.chezmoiscripts/run_after_test.sh" <<'EOF'
#!/bin/bash
echo applied >> "$HOME/runs"
if [ "$SCENARIO" = drift ]; then echo drift > "$HOME/tracked.txt"; fi
EOF
git -C "$origin" add .
git -C "$origin" commit -qm initial
git clone -q "$origin" "$clone"

# 오류와 신호만 모의하고 적용과 검증은 실제 chezmoi로 실행한다.
export REAL_CHEZMOI
REAL_CHEZMOI="$(command -v chezmoi)"
cat > "$root/bin/chezmoi" <<'EOF'
#!/bin/bash
case "$1" in
    --source) exec "$REAL_CHEZMOI" "$@" ;;
    apply|verify) echo "$1" >> "$HOME/calls" ;;
esac
case "$1:$SCENARIO" in
    apply:failure) exit 23 ;;
    apply:HUP|apply:INT|apply:TERM)
        trap '' "$SCENARIO"
        kill -s "$SCENARIO" -- "-$PPID"
        exit 0 ;;
esac
exec "$REAL_CHEZMOI" --source "$SOURCE" "$@"
EOF
cat > "$root/bin/terminal-notifier" <<'EOF'
#!/bin/bash
echo "$*" > "$HOME/notification"
exit 17
EOF
chmod +x "$root/bin/"*

run_update() {
    local status=0 log
    : > "$HOME/calls"
    : > "$HOME/notification"
    set -m
    PATH="$root/bin:$PATH" SOURCE="${3:-$clone}" SCENARIO="${2:-success}" \
        /bin/bash "$updater" > "$output" 2>&1 || status=$?
    set +m
    if [ "$status" -ne "$1" ]; then
        cat "$output" >&2
        exit 1
    fi
    log="$(sed -n '1s/.* log=//p' "$output")"
    test "${log%/*}" = "$XDG_STATE_HOME/dotfiles/logs"
    test -n "$(find "$log" -perm 0600)"
    cmp "$output" "$log"
    [[ $(tail -n 1 "$log") == "[dotfiles-update][end] "*" exit_code=$status" ]]
    if [ "$status" -eq 0 ]; then
        test ! -s "$HOME/notification"
    else
        grep -Fq "종료 코드 $status · $log" "$HOME/notification"
    fi
}

# 원격 커밋을 적용하고 배포용 클론의 로컬 변경만 정리한다.
echo remote > "$origin/home/tracked.txt"
git -C "$origin" commit -qam remote
echo local > "$clone/home/tracked.txt"
git -C "$clone" commit -qam local
previous="$(git -C "$clone" rev-parse HEAD)"
echo modified > "$clone/home/tracked.txt"
echo draft > "$clone/home/draft.txt"
run_update 0
test "$(git -C "$clone" rev-parse HEAD)" = "$(git -C "$origin" rev-parse HEAD)"
test -z "$(git -C "$clone" status --porcelain)"
grep -Fq "$previous" "$output"
grep -Fxq remote "$HOME/tracked.txt"
run_update 0
test "$(cat "$HOME/runs")" = $'applied\napplied'
test "$(cat "$HOME/calls")" = $'apply\nverify'

run_update 1 drift
test "$(cat "$HOME/calls")" = $'apply\nverify'
grep -Fxq drift "$HOME/tracked.txt"
run_update 23 failure
grep -Fq 'could not send notification' "$output"
test "$(cat "$HOME/calls")" = apply
for signal in HUP:129 INT:130 TERM:143; do
    run_update "${signal#*:}" "${signal%:*}"
    test "$(cat "$HOME/calls")" = apply
done

# 원격이나 최소 버전을 확인할 수 없으면 충돌 해결 중인 작업을 보존한다.
echo local > "$clone/home/tracked.txt"
git -C "$clone" commit -qam local
echo upstream > "$origin/home/tracked.txt"
git -C "$origin" commit -qam upstream
if git -C "$clone" pull --rebase -q > "$output" 2>&1; then exit 1; fi
test -d "$clone/.git/rebase-merge"
echo resolving > "$clone/home/tracked.txt"
mv "$origin" "$root/offline"
run_update 128
test ! -s "$HOME/calls"
grep -Fxq resolving "$clone/home/tracked.txt"
mv "$root/offline" "$origin"
echo 99.99.99 > "$origin/.chezmoiversion"
git -C "$origin" commit -qam 'require newer chezmoi'
run_update 1
test ! -s "$HOME/calls"
grep -Fq 'chezmoi upgrade' "$output"
grep -Fxq resolving "$clone/home/tracked.txt"
cp "$repo_dir/.chezmoiversion" "$origin/"
git -C "$origin" commit -qam 'restore supported version'
run_update 0
test ! -d "$clone/.git/rebase-merge"
grep -Fxq upstream "$HOME/tracked.txt"

# 원본의 제외 파일과 중첩 저장소는 삭제하거나 배포하지 않는다.
echo keep > "$clone/home/local.tmp"
run_update 1
test ! -s "$HOME/calls"
grep -Fxq keep "$clone/home/local.tmp"
rm "$clone/home/local.tmp"
git init -q "$clone/home/nested"
run_update 1
test -d "$clone/home/nested/.git"
test ! -s "$HOME/calls"

# 개발 저장소, 심볼릭 링크, 연결된 작업 트리는 초기화 대상에서 제외한다.
development="$root/development"
git clone -q "$origin" "$development"
echo draft > "$development/home/tracked.txt"
run_update 1 success "$development"
grep -Fxq draft "$development/home/tracked.txt"
mv "$clone" "$root/saved"
ln -s "$development" "$clone"
run_update 1
grep -Fxq draft "$development/home/tracked.txt"
unlink "$clone"
git -C "$development" worktree add -q --detach "$clone" HEAD
echo draft > "$clone/home/tracked.txt"
run_update 1
grep -Fq 'not the deployment clone' "$output"
grep -Fxq draft "$clone/home/tracked.txt"
