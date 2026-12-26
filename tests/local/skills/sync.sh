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
mermaid_source="$test_root/upstream/pretty-mermaid/skills/pretty-mermaid"
diff -r "$mermaid_source" "$test_home/.ruler/skills/pretty-mermaid"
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
diff -r "$mermaid_source" "$project/.agents/skills/pretty-mermaid"
git -C "$project" diff --exit-code -- .ruler/skills/okf-consume/SKILL.md

for tool in .claude .agents .kiro; do
    test -d "$test_home/$tool/skills"
    test ! -L "$test_home/$tool/skills"
    for name in pstack okf-generate okf-consume knowledge-wiki pretty-mermaid personal; do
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

# 고정 커밋이 캐시에 있으면 해당 원격 없이 동기화하고, 캐시에 없는 커밋은 중단한다.
pstack_remote="$test_root/upstream/cursor-plugins"
wiki_remote="$test_root/upstream/claude-quickstarts"
mv "$pstack_remote" "$test_root/pstack-disconnected"
mv "$wiki_remote" "$test_root/wiki-disconnected"
run_sync
HOME="$test_home" bash "$project/.ruler/scripts/skills-sync.sh" > "$test_root/project.log" 2>&1 || { cat "$test_root/project.log"; exit 1; }
mv "$test_root/pstack-disconnected" "$pstack_remote"
printf 'version 3\n' >> "$pstack_remote/pstack/skills/fixture/SKILL.md"
git -C "$pstack_remote" commit --quiet -am 'Add uncached fixture commit'
COMMIT=$(git -C "$pstack_remote" rev-parse HEAD) yq -i '.[0].commit = strenv(COMMIT)' "$manifest"
mv "$pstack_remote" "$test_root/pstack-disconnected"
cp -R "$test_home/.agents/skills" "$test_root/before-uncached"
if run_sync > "$test_root/expected-failure.log" 2>&1; then
    echo '[test][error] 캐시에 없는 고정 커밋을 원격 없이 배포했습니다.' >&2
    exit 1
fi
# 실패 원인이 연결을 끊은 Pstack 원격인지 확인한다.
grep -Fq "$pstack_remote" "$test_root/expected-failure.log"
diff -r "$test_root/before-uncached" "$test_home/.agents/skills"
mv "$test_root/pstack-disconnected" "$pstack_remote"
mv "$test_root/wiki-disconnected" "$wiki_remote"
cp "$test_source/dot_ruler/scripts/skills.yaml" "$manifest"

# 원격 브랜치를 되돌리면 철회한 커밋의 내용을 배포하지 않는다.
okf_base=$(git -C "$okf_remote" rev-parse HEAD)
printf 'withdrawn instructions\n' >> "$okf_remote/skills/okf-consume/SKILL.md"
git -C "$okf_remote" commit --quiet -am 'Add withdrawn instructions'
run_sync
grep -Fxq 'withdrawn instructions' "$test_home/.agents/skills/okf-consume/SKILL.md"
git -C "$okf_remote" reset --quiet --hard "$okf_base"
run_sync
for tool in .ruler .claude .agents .kiro; do
    entry="$test_home/$tool/skills/okf-consume/SKILL.md"
    grep -Fxq 'version 1' "$entry"
    if grep -Fxq 'withdrawn instructions' "$entry"; then
        echo "[test][error] $tool에 원격에서 철회한 내용이 남았습니다." >&2
        exit 1
    fi
done

# 진입 파일이 없으면 추가 내용만 배포하지 않고, ~/.skills로 읽는 원본과 기존 출력을 유지한다.
git -C "$okf_remote" rm --quiet skills/okf-consume/SKILL.md
git -C "$okf_remote" commit --quiet -m 'Remove skill entry'
# 원본에는 상대 경로 심볼릭 링크가 있으므로 다른 위치에서도 비교할 수 있게 내용을 복사한다.
cp -RL "$test_home/.ruler/skills" "$test_root/source-before-missing-entry"
cp -R "$test_home/.agents/skills" "$test_root/before-missing-entry"
if run_sync > "$test_root/expected-failure.log" 2>&1; then
    echo '[test][error] 진입 파일 없는 스킬을 배포했습니다.' >&2
    exit 1
fi
grep -Fq 'missing SKILL.md in open-knowledge-format:skills/okf-consume' "$test_root/expected-failure.log"
diff -r "$test_root/source-before-missing-entry" "$test_home/.ruler/skills"
diff -r "$test_root/before-missing-entry" "$test_home/.agents/skills"

# 교체 파일이 진입 파일을 만들면 원본에 진입 파일이 없어도 배포한다.
replace_override="$test_home/.ruler/overrides/okf-consume/SKILL.md.replace"
printf 'replacement entry\n' > "$replace_override"
run_sync
grep -Fxq 'replacement entry' "$test_home/.agents/skills/okf-consume/SKILL.md"
rm "$replace_override"
git -C "$okf_remote" reset --quiet --hard "$okf_base"
run_sync

# 잘못된 진입 파일이 기존 원본과 출력을 바꾸지 않는지 확인한다.
check_invalid_entry() {
    local root=$1 expected=$2
    local entry="$root/.ruler/skills/okf-generate/SKILL.md"
    cp "$entry" "$test_root/previous-entry"
    if HOME="$test_home" bash "$root/.ruler/scripts/skills-sync.sh" > "$test_root/invalid-entry.log" 2>&1; then
        echo "[test][error] 잘못된 진입 파일을 배포했습니다: $root" >&2
        exit 1
    fi
    grep -Fq "$expected" "$test_root/invalid-entry.log"
    cmp "$test_root/previous-entry" "$entry"
    cmp "$test_root/previous-entry" "$root/.agents/skills/okf-generate/SKILL.md"
}
for root in "$project" "$test_home"; do
    replacement="$root/.ruler/overrides/okf-generate/SKILL.md.replace"
    : > "$replacement"
    check_invalid_entry "$root" 'empty SKILL.md.replace'
    rm "$replacement"
done
git -C "$okf_remote" rm --quiet skills/okf-generate/Skill.MD
mkdir "$okf_remote/skills/okf-generate/SKILL.md"
touch "$okf_remote/skills/okf-generate/SKILL.md/nested"
git -C "$okf_remote" add skills/okf-generate
git -C "$okf_remote" commit --quiet -m 'Use a directory as the entry'
for root in "$project" "$test_home"; do
    check_invalid_entry "$root" 'invalid SKILL.md'
done
git -C "$okf_remote" reset --quiet --hard "$okf_base"

# 대소문자를 구분하지 않는 환경에서도 Git 인덱스에 서로 다른 이름을 등록한다.
alias_blob=$(printf 'other spelling\n' | git -C "$okf_remote" hash-object -w --stdin)
git -C "$okf_remote" -c core.ignorecase=false update-index --add --cacheinfo "100644,$alias_blob,skills/okf-generate/skill.md"
git -C "$okf_remote" commit --quiet -m 'Add ambiguous entry names'
for root in "$project" "$test_home"; do
    check_invalid_entry "$root" 'ambiguous SKILL.md'
done

# 정확한 이름이 있으면 압축 해제 순서와 관계없이 그 내용을 배포한다.
canonical_blob=$(printf 'canonical entry\n' | git -C "$okf_remote" hash-object -w --stdin)
git -C "$okf_remote" -c core.ignorecase=false update-index --add --cacheinfo "100644,$canonical_blob,skills/okf-generate/SKILL.md"
git -C "$okf_remote" commit --quiet -m 'Add canonical entry alongside variants'
for root in "$project" "$test_home"; do
    HOME="$test_home" bash "$root/.ruler/scripts/skills-sync.sh" > "$test_root/entry.log" 2>&1 || { cat "$test_root/entry.log"; exit 1; }
    entry="$root/.agents/skills/okf-generate/SKILL.md"
    grep -Fxq 'canonical entry' "$entry"
    cmp "$entry" "$root/.ruler/skills/okf-generate/SKILL.md"
done
git -C "$okf_remote" reset --quiet --mixed "$okf_base"

# 제외 규칙을 빼면 이전 다운로드가 남아 있어도 다시 배포하지 않는다.
project_ignore="$project/.ruler/skills/.gitignore"
cp "$project_ignore" "$test_root/project-gitignore"
grep -vFx '/okf-generate/' "$test_root/project-gitignore" > "$project_ignore"
check_invalid_entry "$project" 'neither ignored nor tracked'
cp "$test_root/project-gitignore" "$project_ignore"

# 직접 추적하는 진입 파일이 비었거나 Ruler가 복사하지 않는 심볼릭 링크이면 배포하지 않는다.
entry="$project/.ruler/skills/okf-consume/SKILL.md"
cp -R "$project/.agents/skills" "$test_root/project-before"
for kind in symlink empty; do
    if [[ $kind == symlink ]]; then
        mv "$entry" "$project/entry.md"
        ln -s ../../../entry.md "$entry"
        test -s "$entry"
    else
        rm "$entry"
        : > "$entry"
    fi
    git -C "$project" add -f .ruler/skills/okf-consume/SKILL.md
    if HOME="$test_home" bash "$project/.ruler/scripts/skills-sync.sh" > "$test_root/project-failure.log" 2>&1; then
        echo "[test][error] 잘못된 프로젝트 진입 파일을 배포했습니다: $kind" >&2
        exit 1
    fi
    grep -Fq 'missing or invalid SKILL.md' "$test_root/project-failure.log"
    diff -r "$test_root/project-before" "$project/.agents/skills"
done
run_chezmoi "$test_home" verify --exclude=scripts --refresh-externals=never
