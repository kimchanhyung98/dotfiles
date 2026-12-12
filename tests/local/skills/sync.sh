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
okf_remote="$test_root/upstream/open-knowledge-format"
git -C "$okf_remote" mv -f skills/okf-generate/SKILL.md skills/okf-generate/Skill.MD
git -C "$okf_remote" commit --quiet -m 'Use a mixed-case skill entry'
configure_chezmoi_test_home "$test_home"
test_source="$test_home/.local/share/chezmoi-test"
cmp "$repo_dir/.ruler/scripts/skills.yaml" "$test_source/dot_ruler/scripts/skills.yaml"
for id in cursor-plugins claude-quickstarts; do
    ID="$id" yq -e '.[] | select(.id == strenv(ID)) | .commit | test("^[0-9a-f]{40}$")' "$test_source/dot_ruler/scripts/skills.yaml" >/dev/null
done
pin_fixture_commits "$test_root/upstream" "$test_source/dot_ruler/scripts/skills.yaml"
yq -i '.[1].setup = "pwd >> setup.log"' "$test_source/dot_ruler/scripts/skills.yaml"
for name in okf-generate okf-consume; do
    mkdir -p "$test_source/dot_ruler/overrides/$name"
    printf 'skill addition\n' > "$test_source/dot_ruler/overrides/$name/SKILL.md.append"
    printf 'README replacement\n' > "$test_source/dot_ruler/overrides/$name/README.md.replace"
    printf 'README prefix\n' > "$test_source/dot_ruler/overrides/$name/README.md.prefix"
    printf 'README addition\n' > "$test_source/dot_ruler/overrides/$name/README.md.append"
    printf 'new notes\n' > "$test_source/dot_ruler/overrides/$name/NOTES.md.append"
    printf 'new custom file\n' > "$test_source/dot_ruler/overrides/$name/CUSTOM.md.replace"
done
printf 'README prefix\nREADME replacement\n\nREADME addition\n' > "$test_root/expected-readme"
export XDG_CACHE_HOME="$test_home/.cache"
fake_bin="$test_root/bin"
mkdir -p "$fake_bin" "$test_home/homebrew/bin"
ln -s "$repo_dir/node_modules/.bin/ruler" "$fake_bin/ruler"
printf '#!/bin/sh\nexit 0\n' > "$test_home/homebrew/bin/brew"
chmod +x "$test_home/homebrew/bin/brew"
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
cmp "$test_home/.ruler/overrides/pstack/SKILL.md.replace" "$test_home/.ruler/skills/pstack/SKILL.md"
wiki="$test_home/.ruler/skills/knowledge-wiki"
wiki_source="$test_root/upstream/claude-quickstarts/managed-agents/knowledge-wiki"
cat "$test_source/dot_ruler/overrides/knowledge-wiki/SKILL.md.prefix" "$wiki_source/skill.md" > "$test_root/wiki-entry"
cmp "$test_root/wiki-entry" "$wiki/SKILL.md"
cmp "$wiki_source/README.md" "$wiki/README.md"
test ! -e "$wiki/quickstart"
if [[ ! -e $wiki_source/SKILL.md ]]; then
    cmp "$wiki_source/skill.md" "$wiki/skill.md"
fi

# 프로젝트 동기화에서도 같은 이름을 사용하고 Git 추적 파일은 그대로 둔다.
project="$test_root/project"
git init --quiet "$project"
mkdir -p "$project/.ruler/skills/okf-consume"
cp -R "$repo_dir/.ruler"/{scripts,overrides,AGENTS.md,ruler.toml} "$project/.ruler/"
pin_fixture_commits "$test_root/upstream" "$project/.ruler/scripts/skills.yaml"
cp "$repo_dir/.ruler/skills/.gitignore" "$project/.ruler/skills/"
ln -s "$repo_dir/node_modules" "$project/node_modules"
printf 'local skill\n' > "$project/.ruler/skills/okf-consume/SKILL.md"
git -C "$project" add -f .ruler/skills/okf-consume/SKILL.md
HOME="$test_home" bash "$project/.ruler/scripts/skills-sync.sh" > "$test_root/project.log" 2>&1 || { cat "$test_root/project.log"; exit 1; }
cmp "$test_root/wiki-entry" "$project/.ruler/skills/knowledge-wiki/SKILL.md"
git -C "$project" diff --exit-code -- .ruler/skills/okf-consume/SKILL.md

for tool in .claude .agents .kiro; do
    test -d "$test_home/$tool/skills"
    test ! -L "$test_home/$tool/skills"
    for name in pstack okf-generate okf-consume knowledge-wiki personal; do
        diff -r "$test_home/.ruler/skills/$name" "$test_home/$tool/skills/$name"
    done
    test -x "$test_home/$tool/skills/pstack/support/run.sh"
    test -f "$test_home/$tool/skills/pstack/skills/fixture/SKILL.md"
done
# 대소문자를 구분하지 않는 파일 시스템에서도 실제 파일명을 확인한다.
for root in "$project" "$test_home"; do
    for name in knowledge-wiki okf-generate; do
        skill="$root/.agents/skills/$name"
        test "$(find "$skill" -maxdepth 1 -name SKILL.md)" = "$skill/SKILL.md"
    done
done
grep -Fxq native "$test_home/.agents/skills/native/SKILL.md"
sed -n '/^# AGENTS.md$/,$p' "$test_home/AGENTS.md" > "$test_root/generated"
cmp "$repo_dir/home/dot_ruler/AGENTS.md" "$test_root/generated"
test "$(grep -c '^# AGENTS.md$' "$test_home/AGENTS.md")" -eq 1
grep -Fxq "$test_home" "$test_home/setup.log"
for name in okf-generate okf-consume; do
    grep -Fxq 'version 1' "$test_home/.ruler/skills/$name/SKILL.md"
    tail -n 1 "$test_home/.ruler/skills/$name/SKILL.md" | cmp "$test_home/.ruler/overrides/$name/SKILL.md.append" -
    cmp "$test_root/expected-readme" "$test_home/.ruler/skills/$name/README.md"
    grep -Fxq 'new notes' "$test_home/.ruler/skills/$name/NOTES.md"
    cmp "$test_home/.ruler/overrides/$name/CUSTOM.md.replace" "$test_home/.ruler/skills/$name/CUSTOM.md"
    test ! -e "$test_home/.ruler/skills/$name/SKILL.md.append"
    test ! -e "$test_home/.ruler/skills/$name/README.md.replace"
done

# 원격 브랜치가 바뀌어도 프로젝트와 홈은 지정한 커밋만 배포한다.
advance_skills_remote "$remote" pstack
printf 'updated wiki instructions\n' >> "$wiki_source/skill.md"
git -C "$wiki_source" commit --quiet -am 'Update wiki fixture'
run_sync
HOME="$test_home" bash "$project/.ruler/scripts/skills-sync.sh" > "$test_root/project.log" 2>&1 || { cat "$test_root/project.log"; exit 1; }
for root in "$project" "$test_home"; do
    test ! -e "$root/.agents/skills/pstack/new.md"
    grep -Fxq 'version 1' "$root/.agents/skills/pstack/skills/fixture/SKILL.md"
    cmp "$test_root/wiki-entry" "$root/.agents/skills/knowledge-wiki/SKILL.md"
done

manifest="$test_home/.ruler/scripts/skills.yaml"
yq -i '.[0].commit = "main"' "$manifest"
if run_sync > "$test_root/expected-failure.log" 2>&1; then
    echo '[test][error] 브랜치 이름을 고정 커밋으로 허용했습니다.' >&2
    exit 1
fi
grep -Fq 'invalid commit for cursor-plugins' "$test_root/expected-failure.log"
test ! -e "$test_home/.ruler/skills/pstack/new.md"

# 고정 커밋과 브랜치 원문을 갱신한 뒤 추가·교체 내용을 중복 없이 적용한다.
pin_fixture_commits "$test_root/upstream" "$manifest"
cat "$test_source/dot_ruler/overrides/knowledge-wiki/SKILL.md.prefix" "$wiki_source/skill.md" > "$test_root/wiki-entry"
for entry in okf-generate/Skill.MD okf-consume/SKILL.md; do
    printf 'updated upstream instructions\n' >> "$okf_remote/skills/$entry"
    printf 'updated upstream README\n' >> "$okf_remote/skills/${entry%/*}/README.md"
done
git -C "$okf_remote" commit --quiet -am 'Update OKF instructions'
run_sync
for tool in .ruler .claude .agents .kiro; do
    test -f "$test_home/$tool/skills/pstack/new.md"
    cmp "$test_root/wiki-entry" "$test_home/$tool/skills/knowledge-wiki/SKILL.md"
    test ! -e "$test_home/$tool/skills/pstack/retired"
    for name in okf-generate okf-consume; do
        grep -Fxq 'updated upstream instructions' "$test_home/$tool/skills/$name/SKILL.md"
        test "$(grep -Fxc 'skill addition' "$test_home/$tool/skills/$name/SKILL.md")" -eq 1
        cmp "$test_root/expected-readme" "$test_home/$tool/skills/$name/README.md"
        test "$(grep -Fxc 'new notes' "$test_home/$tool/skills/$name/NOTES.md")" -eq 1
        cmp "$test_home/.ruler/overrides/$name/CUSTOM.md.replace" "$test_home/$tool/skills/$name/CUSTOM.md"
    done
done
test "$(grep -Fxc "$test_home" "$test_home/setup.log")" -eq 3
grep -Fxq native "$test_home/.agents/skills/native/SKILL.md"

# 추가·교체 대상이 디렉터리이면 기존 배포본을 보존합니다.
cp -R "$test_home/.agents/skills" "$test_root/before-override-failure"
for operation in replace prefix append; do
    printf 'invalid override\n' > "$test_home/.ruler/overrides/okf-consume/support.$operation"
    if run_sync > "$test_root/expected-failure.log" 2>&1; then
        echo "[test][error] 디렉터리에 $operation 요청이 성공했습니다." >&2
        exit 1
    fi
    diff -r "$test_root/before-override-failure" "$test_home/.agents/skills"
    rm "$test_home/.ruler/overrides/okf-consume/support.$operation"
done

# 원격의 심볼릭 링크를 통해 스킬 디렉터리 밖의 파일을 수정하지 않습니다.
printf 'personal content\n' > "$test_home/outside.md"
cp "$test_home/outside.md" "$test_root/outside-before.md"
ln -s ../../../outside.md "$okf_remote/skills/okf-consume/linked.md"
git -C "$okf_remote" add skills/okf-consume/linked.md
git -C "$okf_remote" commit --quiet -m 'Add symlink fixture'
for operation in replace prefix append; do
    printf 'invalid override\n' > "$test_home/.ruler/overrides/okf-consume/linked.md.$operation"
    if run_sync > "$test_root/expected-failure.log" 2>&1; then
        echo "[test][error] 심볼릭 링크에 $operation 요청이 성공했습니다." >&2
        exit 1
    fi
    cmp "$test_root/outside-before.md" "$test_home/outside.md"
    diff -r "$test_root/before-override-failure" "$test_home/.agents/skills"
    rm "$test_home/.ruler/overrides/okf-consume/linked.md.$operation"
done

# 같은 id의 URL을 바꾸면 기존 브랜치 캐시도 새 원격에서 갱신한다.
git clone --quiet "$okf_remote" "$test_root/fork"
remote="$test_root/fork"
printf 'fork update\n' > "$remote/skills/okf-consume/fork.md"
git -C "$remote" add .
git -C "$remote" commit --quiet -m 'Fork skills fixture'
SKILLS_URL="file://$remote" yq -i '.[1].url = strenv(SKILLS_URL)' "$manifest"
run_sync
for tool in .ruler .claude .agents .kiro; do
    grep -Fxq 'fork update' "$test_home/$tool/skills/okf-consume/fork.md"
done

# setup 실패가 이후 명령과 Ruler 배포를 막는지 확인합니다.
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
cp "$test_source/dot_ruler/scripts/skills.yaml" "$manifest"
run_chezmoi "$test_home" verify --exclude=scripts --refresh-externals=never
