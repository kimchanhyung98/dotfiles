#!/usr/bin/env bash

set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
# shellcheck source=tests/fixtures/skills-remote.sh
source "$repo_dir/tests/fixtures/skills-remote.sh"
test_root="$(mktemp -d)"
test_root="$(cd "$test_root" && pwd -P)"
trap 'rm -rf "$test_root"' EXIT
project="$test_root/project"
remote="$test_root/upstream/cursor-plugins"
export HOME="$test_root/home"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$HOME" "$test_root/bin" "$project/.ruler/skills/local" "$project/.agents/skills/personal"
configure_skills_remotes "$test_root/upstream" "$repo_dir/.ruler/scripts/skills.yaml"
git init --quiet "$project"
cp "$repo_dir/"{Makefile,package.json,.gitignore} "$project/"
cp "$repo_dir/.ruler/"{AGENTS.md,ruler.toml} "$project/.ruler/"
cp -R "$repo_dir/.ruler/scripts" "$project/.ruler/"
cp "$repo_dir/.ruler/skills/.gitignore" "$project/.ruler/skills/"
ln -s "$repo_dir/node_modules" "$project/node_modules"
printf '%s\n' '---' 'name: local' 'description: local fixture' '---' 'local skill' > "$project/.ruler/skills/local/SKILL.md"
cp "$project/.ruler/skills/local/SKILL.md" "$test_root/local.md"
printf 'personal skill\n' > "$project/.agents/skills/personal/SKILL.md"

# 설치 도구만 대체하고 Git 동기화와 Ruler 배포는 실제로 실행합니다.
cat > "$test_root/bin/docker" <<'EOF'
#!/bin/sh
test "$*" = info || exit 1
printf 'docker: %s\n' "$*" >> "$HOME/init.log"
EOF
cat > "$test_root/bin/npm" <<'EOF'
#!/bin/sh
test "$*" = ci || exit 1
printf 'npm: %s\n' "$*" >> "$HOME/init.log"
EOF
cat > "$test_root/bin/uv" <<'EOF'
#!/bin/bash
set -euo pipefail
printf '%s %s\n' "$PWD" "$*" >> "$HOME/setup.log"
if [[ ${FAIL_SKILLS_SETUP:-0} == 1 ]]; then exit 23; fi
if [[ $1 == venv ]]; then
    mkdir -p "$2/bin"
    printf '#!/bin/sh\nexit 0\n' > "$2/bin/python"
    chmod +x "$2/bin/python"
fi
EOF
chmod +x "$test_root/bin/"{docker,npm,uv}
export PATH="$test_root/bin:$PATH"

run_sync() {
    bash "$project/.ruler/scripts/skills-sync.sh" > "$test_root/sync.log" 2>&1 || {
        cat "$test_root/sync.log" >&2
        return 1
    }
}

# make init에서 프로젝트 스킬과 실행 환경 준비까지 연결됩니다.
(cd "$project" && make init) > "$test_root/init.log" 2>&1 || { cat "$test_root/init.log" >&2; exit 1; }
grep -Fxq 'docker: info' "$HOME/init.log"
grep -Fxq 'npm: ci' "$HOME/init.log"
diff -r "$remote/pstack" "$project/.ruler/skills/pstack"
for name in okf-generate okf-consume; do
    diff -r "$test_root/upstream/open-knowledge-format/skills/$name" "$project/.ruler/skills/$name"
done
for tool in .claude .agents .kiro; do
    for name in pstack okf-generate okf-consume local; do
        diff -r "$project/.ruler/skills/$name" "$project/$tool/skills/$name"
    done
    test -x "$project/$tool/skills/pstack/support/run.sh"
done
grep -Fxq "$project venv .ruler/.venv" "$HOME/setup.log"
grep -Fxq "$project pip install --python .ruler/.venv/bin/python pyyaml" "$HOME/setup.log"

# 재실행은 추가·수정·삭제를 반영하고 로컬 스킬과 기존 가상환경을 보존합니다.
advance_skills_remote "$remote" pstack
run_sync
for tool in .ruler .claude .agents .kiro; do
    diff -r "$remote/pstack" "$project/$tool/skills/pstack"
    cmp "$test_root/local.md" "$project/$tool/skills/local/SKILL.md"
done
grep -Fxq 'personal skill' "$project/.agents/skills/personal/SKILL.md"
test "$(grep -c ' venv ' "$HOME/setup.log")" -eq 1
test "$(grep -c ' pip install ' "$HOME/setup.log")" -eq 2

# 외부 스킬 내부에 추적 중인 파일이 있어도 같은 폴더의 외부 파일을 갱신합니다.
printf 'tracked customization\n' > "$project/.ruler/skills/pstack/support/local.sh"
git -C "$project" add -f .ruler/skills/pstack/support/local.sh
run_sync
for tool in .ruler .claude .agents .kiro; do
    grep -Fxq 'tracked customization' "$project/$tool/skills/pstack/support/local.sh"
    cmp "$remote/pstack/support/run.sh" "$project/$tool/skills/pstack/support/run.sh"
    test -x "$project/$tool/skills/pstack/support/run.sh"
done

# 같은 id의 URL을 바꾸면 기존 캐시도 새 원격에서 갱신합니다.
git clone --quiet "$remote" "$test_root/fork"
remote="$test_root/fork"
printf 'fork update\n' > "$remote/pstack/fork.md"
git -C "$remote" add .
git -C "$remote" commit --quiet -m 'Fork skills fixture'
SKILLS_URL="file://$remote" yq -i '.[0].url = strenv(SKILLS_URL)' "$project/.ruler/scripts/skills.yaml"
run_sync
for tool in .ruler .claude .agents .kiro; do
    grep -Fxq 'fork update' "$project/$tool/skills/pstack/fork.md"
done

# 준비 명령이 실패하면 다음 명령과 새 스킬 배포가 중단됩니다.
printf 'pending update\n' > "$remote/pstack/pending.md"
git -C "$remote" add .
git -C "$remote" commit --quiet -m 'Pending skills fixture'
manifest="$project/.ruler/scripts/skills.yaml"
cp "$manifest" "$test_root/skills.yaml"
yq -i '.[1].setup += "\ntouch setup-should-not-run"' "$manifest"
cp -R "$project/.agents/skills" "$test_root/before-failure"
if FAIL_SKILLS_SETUP=1 run_sync > "$test_root/expected-failure.log" 2>&1; then
    echo '[test][error] setup 실패가 성공으로 처리되었습니다.' >&2
    exit 1
fi
test ! -e "$project/setup-should-not-run"
diff -r "$test_root/before-failure" "$project/.agents/skills"
cp "$test_root/skills.yaml" "$manifest"
run_sync
test -f "$project/.agents/skills/pstack/pending.md"

# 원격 갱신 실패도 기존 배포본을 보존합니다.
cp -R "$project/.agents/skills" "$test_root/before-remote-failure"
mv "$remote" "$test_root/disconnected"
if run_sync > "$test_root/expected-failure.log" 2>&1; then
    echo '[test][error] 원격 실패가 성공으로 처리되었습니다.' >&2
    exit 1
fi
diff -r "$test_root/before-remote-failure" "$project/.agents/skills"
