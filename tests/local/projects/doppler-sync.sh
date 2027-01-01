#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
sync_env="$repo_dir/home/dot_local/bin/executable_projects-doppler-sync"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
export HOME="$root/home" PROJECTS_ROOT="$root/projects" GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL="$HOME/.gitconfig" XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$HOME/.local/bin" "$PROJECTS_ROOT"
git config --file "$GIT_CONFIG_GLOBAL" core.excludesfile "$repo_dir/home/dot_gitignore_global"

cat > "$HOME/.local/bin/doppler" <<'EOF'
#!/bin/bash
set -eu
case " $* " in
    *' me '*) echo me >> "$HOME/auth"; test -f "$HOME/session"; exit ;;
    *' login '*) echo login >> "$HOME/auth"; touch "$HOME/session"; exit ;;
    *' secrets download '*) while [ "$1" != --project ]; do shift; done ;;
    *) exit 1 ;;
esac
echo "$2" >> "$HOME/calls"
case "$2" in
    failed) echo partial; exit 1 ;;
    empty) exit 0 ;;
    concurrent) echo local > "$PROJECTS_ROOT/$2/.env" ;;
    redirected) ln -s "$HOME" "$PROJECTS_ROOT/$2/.env" ;;
    changed) echo '!.env' > "$PROJECTS_ROOT/$2/.gitignore" ;;
esac
echo TOKEN=fixture
EOF
chmod +x "$HOME/.local/bin/doppler"

# 대상이 없으면 인증도 시도하지 않는다.
cd "$PROJECTS_ROOT"
for project in existing dangling tracked visible temp-visible broken wrong-root "$root/outside"; do
    git init -q "$project"
done
git -C wrong-root config core.worktree "$root/outside"
ln -s "$root/outside" linked
mkdir linked-git non-repo
ln -s "$root/outside/.git" linked-git/.git
echo invalid > broken/.git/index
echo original > existing/.env
ln -s missing dangling/.env
touch tracked/.env
git -C tracked add -f .env
rm tracked/.env
echo '!.env' > visible/.gitignore
echo '!.env.tmp.*' > temp-visible/.gitignore
bash "$sync_env" >/dev/null 2>"$root/errors"
test ! -e "$HOME/auth"
test ! -e "$HOME/calls"

for project in matched failed empty concurrent redirected changed; do
    git init -q "$project"
done
git -C matched -c user.name=Test -c user.email=test@example.com commit --allow-empty -qm initial
git -C matched worktree add -q --detach "$PROJECTS_ROOT/worktree"
if bash "$sync_env" </dev/null 2>"$root/errors"; then exit 1; fi
test "$(cat "$HOME/auth")" = me
test ! -e "$HOME/calls"
: > "$HOME/auth"

# 대화형 터미널에서는 한 번 로그인하고 인증을 다시 확인한다.
if [ "$(uname -s)" = Darwin ]; then
    script_args=(-q /dev/null bash "$sync_env")
else
    printf -v sync_command 'bash %q' "$sync_env"
    script_args=(-q -e -c "$sync_command" /dev/null)
fi
# 상위 훅의 인덱스가 있어도 각 저장소의 추적 여부를 확인한다.
GIT_INDEX_FILE="$PWD/matched/.git/index" script "${script_args[@]}" </dev/null >"$root/log" 2>"$root/errors"
grep -Fq 'download failed: failed' "$root/log"
grep -Fq 'empty config: empty' "$root/log"
test "$(cat "$HOME/auth")" = $'me\nlogin\nme'
printf '%s\n' changed concurrent empty failed matched redirected worktree | \
    diff -u - <(LC_ALL=C sort "$HOME/calls")
for project in matched worktree; do
    test -n "$(find "$project/.env" -type f -perm 0600)"
    grep -Fxq TOKEN=fixture "$project/.env"
done
grep -Fxq original existing/.env
grep -Fxq local concurrent/.env
test "$(readlink dangling/.env)" = missing
test "$(readlink redirected/.env)" = "$HOME"
for project in tracked changed empty failed; do
    test ! -e "$project/.env"
done
test -z "$(find "$root" -name '.env.tmp.*')"
if grep -Eq 'TOKEN=fixture|partial' "$root/log" "$root/errors"; then exit 1; fi
