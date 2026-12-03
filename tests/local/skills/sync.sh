#!/usr/bin/env bash
set -euo pipefail

tests_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"
# shellcheck source=tests/fixtures/skills-remote.sh
source "$tests_root/fixtures/skills-remote.sh"
test_root=$(mktemp -d)
trap 'rm -rf "$test_root"' EXIT
test_home="$test_root/home"
remote="$test_root/upstream/cursor-plugins"
configure_skills_remotes "$test_root/upstream" "$repo_dir/home/dot_ruler/scripts/skills.yaml"
configure_chezmoi_test_home "$test_home"
export XDG_CACHE_HOME="$test_home/.cache"
fake_bin="$test_root/bin"
mkdir -p "$fake_bin" "$test_home/homebrew/bin"
ln -s "$repo_dir/node_modules/.bin/ruler" "$fake_bin/ruler"
printf '#!/bin/sh\nexit 0\n' > "$test_home/homebrew/bin/brew"
cat > "$fake_bin/uv" <<'UV'
#!/bin/bash
set -euo pipefail
printf '%s %s\n' "$PWD" "$*" >> "$HOME/setup.log"
if [[ $1 == venv ]]; then
    mkdir -p "$2/bin"
    printf '#!/bin/sh\nexit 0\n' > "$2/bin/python"
    chmod +x "$2/bin/python"
fi
UV
chmod +x "$fake_bin/uv" "$test_home/homebrew/bin/brew"
export PATH="$fake_bin:$PATH"

run_sync() {
    HOME="$test_home" "$test_home/.local/bin/skills-sync" > "$test_root/sync.log" 2>&1 || {
        cat "$test_root/sync.log" >&2
        return 1
    }
}

# 구 공용 경로를 정리한 뒤 현재 원본을 적용합니다.
mkdir -p "$test_home/.skills/old"
printf 'old skill\n' > "$test_home/.skills/old/SKILL.md"
printf 'legacy instructions\n' > "$test_home/AGENTS.md"
for tool in .claude .agents .kiro; do
    mkdir -p "$test_home/$tool"
    ln -s ../.skills "$test_home/$tool/skills"
done
HOME="$test_home" bash "$repo_dir/home/.chezmoiscripts/run_once_before_00-ruler-migrate.sh.tmpl"
test ! -e "$test_home/.skills"

# 조회·파일 배포에서는 원격 저장소를 읽지 않습니다.
mv "$remote" "$test_root/disconnected"
run_chezmoi "$test_home" cat "$test_home/.ruler/AGENTS.md" > "$test_root/agents"
cmp "$repo_dir/home/dot_ruler/AGENTS.md" "$test_root/agents"
run_chezmoi "$test_home" apply --force --exclude=scripts --refresh-externals=never
test ! -e "$test_home/.cache/ruler/upstream"
mv "$test_root/disconnected" "$remote"
mkdir -p "$test_home/.ruler/skills/personal" "$test_home/.agents/skills/native"
printf 'personal\n' > "$test_home/.ruler/skills/personal/SKILL.md"
printf 'native\n' > "$test_home/.agents/skills/native/SKILL.md"
run_chezmoi "$test_home" execute-template < "$repo_dir/home/.chezmoiscripts/run_after_06-skills.sh.tmpl" > "$test_root/hook.sh"
HOME="$test_home" bash "$test_root/hook.sh" > "$test_root/hook.log" 2>&1 || { cat "$test_root/hook.log"; exit 1; }
test "$(readlink "$test_home/.skills")" = .ruler/skills
test ! -e "$test_home/.ruler/skills/old"
test ! -e "$test_home/.ruler/skills/pstack/SKILL.md"
for tool in .claude .agents .kiro; do
    test -d "$test_home/$tool/skills"
    test ! -L "$test_home/$tool/skills"
    for name in pstack okf-generate okf-consume personal; do
        diff -r "$test_home/.ruler/skills/$name" "$test_home/$tool/skills/$name"
    done
    test -x "$test_home/$tool/skills/pstack/support/run.sh"
done
grep -Fxq native "$test_home/.agents/skills/native/SKILL.md"
sed -n '/^# AGENTS.md$/,$p' "$test_home/AGENTS.md" > "$test_root/generated"
cmp "$repo_dir/home/dot_ruler/AGENTS.md" "$test_root/generated"
test "$(grep -c '^# AGENTS.md$' "$test_home/AGENTS.md")" -eq 1
grep -Fxq "$test_home venv .ruler/.venv" "$test_home/setup.log"
grep -Fxq "$test_home pip install --python .ruler/.venv/bin/python pyyaml" "$test_home/setup.log"

# 매번 브랜치를 갱신하고 재실행은 기존 가상환경을 사용합니다.
advance_skills_remote "$remote" pstack
run_sync
for tool in .ruler .claude .agents .kiro; do
    test -f "$test_home/$tool/skills/pstack/new.md"
    test ! -e "$test_home/$tool/skills/pstack/retired"
done
test "$(grep -c ' venv ' "$test_home/setup.log")" -eq 1
test "$(grep -c ' pip install ' "$test_home/setup.log")" -eq 2
grep -Fxq native "$test_home/.agents/skills/native/SKILL.md"

# 같은 id의 URL을 바꾸면 기존 캐시도 새 원격에서 갱신합니다.
cp "$test_home/.ruler/scripts/skills.yaml" "$test_root/original-skills.yaml"
git clone --quiet "$remote" "$test_root/fork"
remote="$test_root/fork"
printf 'fork update\n' > "$remote/pstack/fork.md"
git -C "$remote" add .
git -C "$remote" commit --quiet -m 'Fork skills fixture'
SKILLS_URL="file://$remote" yq -i '.[0].url = strenv(SKILLS_URL)' "$test_home/.ruler/scripts/skills.yaml"
run_sync
for tool in .ruler .claude .agents .kiro; do
    grep -Fxq 'fork update' "$test_home/$tool/skills/pstack/fork.md"
done

# setup 실패가 이후 명령과 Ruler 배포를 막는지 확인합니다.
manifest="$test_home/.ruler/scripts/skills.yaml"
cp "$manifest" "$test_root/skills.yaml"
yq -i '.[0].setup = "false\ntouch setup-should-not-run"' "$manifest"
cp -R "$test_home/.agents/skills" "$test_root/before"
if run_sync > "$test_root/expected-failure.log" 2>&1; then
    echo '[test][error] setup 실패가 성공으로 처리되었습니다.' >&2
    exit 1
fi
test ! -e "$test_home/setup-should-not-run"
diff -r "$test_root/before" "$test_home/.agents/skills"
cp "$test_root/skills.yaml" "$manifest"

# 원격 실패 시 기존 배포본이 유지됩니다.
mv "$remote" "$test_root/disconnected"
if run_sync > "$test_root/expected-failure.log" 2>&1; then
    echo '[test][error] 원격 실패가 성공으로 처리되었습니다.' >&2
    exit 1
fi
diff -r "$test_root/before" "$test_home/.agents/skills"
mv "$test_root/disconnected" "$remote"
cp "$test_root/original-skills.yaml" "$manifest"
run_chezmoi "$test_home" verify --exclude=scripts --refresh-externals=never
