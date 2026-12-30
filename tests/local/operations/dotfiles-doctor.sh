#!/usr/bin/env bash
set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$tests_root/lib/chezmoi-test.sh"

root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
logs="$root/state/dotfiles/logs"
bin="$root/bin"
mkdir -p "$bin" "$logs" "$root/home"
configure_chezmoi_test_home "$root/home"
run_chezmoi "$root/home" apply --exclude=scripts,externals --refresh-externals=never

cd "$root/home"
mkdir -p .oh-my-zsh .config/tokscale
touch AGENTS.md .local/bin/dotfiles-update .config/tokscale/submit.sh
chmod +x .local/bin/dotfiles-update .config/tokscale/submit.sh
echo '- skills: [{name: fixture}]' > .ruler/scripts/skills.yaml
for dir in .ruler .agents .claude .kiro; do
    mkdir -p "$dir/skills/fixture"
    echo fixture > "$dir/skills/fixture/SKILL.md"
done

# 호스트에 설치된 도구와 실제 예약 작업을 조회하지 않는다.
for tool in date grep readlink tail yq; do
    ln -s "$(command -v "$tool")" "$bin/$tool"
done
for tool in sw_vers zsh git vim doppler claude codex; do
    printf '#!/bin/bash\necho fixture\n' > "$bin/$tool"
    chmod +x "$bin/$tool"
done
printf '#!/bin/bash\necho Darwin\n' > "$bin/uname"
printf '#!/bin/bash\ntest "$1" = print && test "$2" != "gui/$UID/$MISSING_AGENT"\n' > "$bin/launchctl"
chmod +x "$bin/uname" "$bin/launchctl"

run_doctor() {
    local status=0
    env -i HOME="$PWD" PATH="$bin" XDG_STATE_HOME="$root/state" MISSING_AGENT="${2:-}" \
        /bin/bash .local/bin/dotfiles-doctor > "$root/output" 2>&1 || status=$?
    if [ "$status" -ne "$1" ]; then
        cat "$root/output" >&2
        exit 1
    fi
}

run_doctor 0
grep -Fq 'no log yet' "$root/output"
echo '[dotfiles-update][end] 2026-12-01T12:00:00+0900 exit_code=23' > "$logs/update-20261201-120000-1.log"
run_doctor 1
grep -Fq 'exit_code=23' "$root/output"
latest="$logs/update-20261216-120000-2.log"
echo 'in progress' > "$latest"
run_doctor 1
grep -Fq 'incomplete' "$root/output"
echo '[dotfiles-update][end] 2026-12-16T12:00:00+0900 exit_code=0' >> "$latest"
run_doctor 0

for agent in dev.dotfiles.update ai.tokscale.submit; do
    run_doctor 1 "$agent"
done
: > .agents/skills/fixture/SKILL.md
printf '#!/bin/bash\nexit 1\n' > "$bin/git"
run_doctor 1
grep -Fq '.agents/skills/fixture/SKILL.md' "$root/output"
grep -Fq 'git (version command failed)' "$root/output"
