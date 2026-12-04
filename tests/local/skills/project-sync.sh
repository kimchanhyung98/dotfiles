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
yq -i '.[1].setup = "pwd >> setup.log"' "$project/.ruler/scripts/skills.yaml"
cp "$repo_dir/.ruler/skills/.gitignore" "$project/.ruler/skills/"
for name in okf-generate okf-consume; do
    mkdir -p "$project/.ruler/overrides/$name"
    printf 'skill addition\n' > "$project/.ruler/overrides/$name/SKILL.md.append"
    printf 'README replacement\n' > "$project/.ruler/overrides/$name/README.md.replace"
    printf 'README addition\n' > "$project/.ruler/overrides/$name/README.md.append"
    printf 'new notes\n' > "$project/.ruler/overrides/$name/NOTES.md.append"
    printf 'new custom file\n' > "$project/.ruler/overrides/$name/CUSTOM.md.replace"
    printf 'not an override\n' > "$project/.ruler/overrides/$name/ignore.txt"
done
printf 'README replacement\n\nREADME addition\n' > "$test_root/expected-readme"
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
chmod +x "$test_root/bin/"{docker,npm}
export PATH="$test_root/bin:$PATH"

run_sync() {
    bash "$project/.ruler/scripts/skills-sync.sh" > "$test_root/sync.log" 2>&1 || {
        cat "$test_root/sync.log" >&2
        return 1
    }
}

# make init에서 프로젝트 스킬 동기화와 준비 명령까지 연결됩니다.
(cd "$project" && make init) > "$test_root/init.log" 2>&1 || { cat "$test_root/init.log" >&2; exit 1; }
grep -Fxq 'docker: info' "$HOME/init.log"
grep -Fxq 'npm: ci' "$HOME/init.log"
sed -n '/^# AGENTS.md$/,$p' "$project/AGENTS.md" > "$test_root/generated-instructions"
cmp "$repo_dir/.ruler/AGENTS.md" "$test_root/generated-instructions"
diff -r "$remote/pstack" "$project/.ruler/skills/pstack"
for name in okf-generate okf-consume; do
    diff -r --exclude=SKILL.md --exclude=README.md --exclude=NOTES.md --exclude=CUSTOM.md "$test_root/upstream/open-knowledge-format/skills/$name" "$project/.ruler/skills/$name"
    grep -Fxq 'version 1' "$project/.ruler/skills/$name/SKILL.md"
    tail -n 1 "$project/.ruler/skills/$name/SKILL.md" | cmp "$project/.ruler/overrides/$name/SKILL.md.append" -
    cmp "$test_root/expected-readme" "$project/.ruler/skills/$name/README.md"
    grep -Fxq 'new notes' "$project/.ruler/skills/$name/NOTES.md"
    cmp "$project/.ruler/overrides/$name/CUSTOM.md.replace" "$project/.ruler/skills/$name/CUSTOM.md"
    test ! -e "$project/.ruler/skills/$name/ignore.txt"
    test ! -e "$project/.ruler/skills/$name/SKILL.md.append"
    test ! -e "$project/.ruler/skills/$name/README.md.replace"
done
for tool in .claude .agents .kiro; do
    for name in pstack okf-generate okf-consume local; do
        diff -r "$project/.ruler/skills/$name" "$project/$tool/skills/$name"
    done
    test -x "$project/$tool/skills/pstack/support/run.sh"
done
grep -Fxq "$project" "$project/setup.log"

# 재실행은 추가·수정·삭제를 반영하고 로컬 스킬을 보존합니다.
advance_skills_remote "$remote" pstack
for name in okf-generate okf-consume; do
    printf 'updated upstream instructions\n' >> "$test_root/upstream/open-knowledge-format/skills/$name/SKILL.md"
    printf 'updated upstream README\n' >> "$test_root/upstream/open-knowledge-format/skills/$name/README.md"
done
git -C "$test_root/upstream/open-knowledge-format" commit --quiet -am 'Update OKF instructions'
run_sync
for tool in .ruler .claude .agents .kiro; do
    diff -r "$remote/pstack" "$project/$tool/skills/pstack"
    cmp "$test_root/local.md" "$project/$tool/skills/local/SKILL.md"
    for name in okf-generate okf-consume; do
        grep -Fxq 'updated upstream instructions' "$project/$tool/skills/$name/SKILL.md"
        tail -n 1 "$project/$tool/skills/$name/SKILL.md" | cmp "$project/.ruler/overrides/$name/SKILL.md.append" -
        test "$(grep -Fxc 'skill addition' "$project/$tool/skills/$name/SKILL.md")" -eq 1
        cmp "$test_root/expected-readme" "$project/$tool/skills/$name/README.md"
        test "$(grep -Fxc 'new notes' "$project/$tool/skills/$name/NOTES.md")" -eq 1
        cmp "$project/.ruler/overrides/$name/CUSTOM.md.replace" "$project/$tool/skills/$name/CUSTOM.md"
    done
done
grep -Fxq 'personal skill' "$project/.agents/skills/personal/SKILL.md"
test "$(grep -Fxc "$project" "$project/setup.log")" -eq 2

# 추가·교체 대상이 디렉터리이면 배포 전에 실패합니다.
cp -R "$project/.agents/skills" "$test_root/before-override-failure"
for operation in replace append; do
    printf 'invalid override\n' > "$project/.ruler/overrides/okf-consume/support.$operation"
    if run_sync > "$test_root/expected-failure.log" 2>&1; then
        echo "[test][error] 디렉터리에 $operation 요청이 성공했습니다." >&2
        exit 1
    fi
    diff -r "$test_root/before-override-failure" "$project/.agents/skills"
    rm "$project/.ruler/overrides/okf-consume/support.$operation"
done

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
yq -i '.[1].setup = "false\ntouch setup-should-not-run"' "$manifest"
cp -R "$project/.agents/skills" "$test_root/before-failure"
if run_sync > "$test_root/expected-failure.log" 2>&1; then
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
