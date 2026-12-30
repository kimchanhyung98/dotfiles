#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"

test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
configure_chezmoi_test_home "$test_home"

render_plist_json() {
    local source_file="$1"
    local name="$2"
    local rendered="$test_home/$name.plist"
    local json="$test_home/$name.json"
    run_chezmoi "$test_home" execute-template < "$source_file" > "$rendered"
    plutil -lint "$rendered" >/dev/null
    plutil -convert json -o "$json" "$rendered"
    printf '%s\n' "$json"
}

tokscale_json="$(render_plist_json \
    "$repo_dir/home/Library/LaunchAgents/ai.tokscale.submit.plist.tmpl" tokscale)"
dotfiles_plist="$repo_dir/home/Library/LaunchAgents/dev.dotfiles.update.plist.tmpl"
dotfiles_registrar="$repo_dir/home/.chezmoiscripts/darwin/run_onchange_after_08-dotfiles-update-launchd.sh.tmpl"
data_home="$test_home/data & files"
state_home="$test_home/state & logs"
dotfiles_json="$(XDG_DATA_HOME="$data_home" XDG_STATE_HOME="$state_home" render_plist_json "$dotfiles_plist" dotfiles)"
jq -e --arg data "$data_home" --arg state "$state_home" '
    .EnvironmentVariables | .XDG_DATA_HOME == $data and .XDG_STATE_HOME == $state
' "$dotfiles_json" >/dev/null

# 경로만 바뀌어도 chezmoi가 등록 스크립트를 다시 실행해야 한다.
default="$(XDG_DATA_HOME="" run_chezmoi "$test_home" execute-template < "$dotfiles_registrar")"
custom="$(XDG_DATA_HOME="$data_home" run_chezmoi "$test_home" execute-template < "$dotfiles_registrar")"
test "$default" != "$custom"

tokscale_submit="$test_home/tokscale-submit.sh"
run_chezmoi "$test_home" execute-template \
    < "$repo_dir/home/dot_config/tokscale/executable_submit.sh.tmpl" \
    > "$tokscale_submit"
bash -n "$tokscale_submit"
grep -Fq 'export TZ="Asia/Seoul"' "$tokscale_submit"
grep -Fq 'export TOKSCALE_DEVICE_NAME=' "$tokscale_submit"
grep -Fq 'bunx tokscale@latest whoami' "$tokscale_submit"
grep -Fq 'bunx tokscale@latest submit' "$tokscale_submit"

mkdir -p "$test_home/.bun/bin" "$test_home/.config/tokscale"
touch "$test_home/.config/tokscale/credentials.json"
tokscale_call_log="$test_home/tokscale-calls.log"
cat > "$test_home/.bun/bin/bunx" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

test "${1:-}" = "tokscale@latest"
case "${2:-}" in
    whoami)
        printf 'whoami\n' >> "$TOKSCALE_CALL_LOG"
        ;;
    submit)
        IFS= read -r answer
        test "$answer" = "n"
        if IFS= read -r extra; then
            exit 1
        fi
        printf 'submit:%s\n' "$answer" >> "$TOKSCALE_CALL_LOG"
        ;;
    *) exit 1 ;;
esac
EOF
chmod +x "$test_home/.bun/bin/bunx"
HOME="$test_home" TOKSCALE_CALL_LOG="$tokscale_call_log" bash "$tokscale_submit"
test "$(sed -n '1p' "$tokscale_call_log")" = "whoami"
test "$(sed -n '2p' "$tokscale_call_log")" = "submit:n"

jq -e '
    .Label == "ai.tokscale.submit"
    and .RunAtLoad == false
    and ([.StartCalendarInterval[].Day] == [1,4,7,10,13,16,19,22,25,28])
    and ([.StartCalendarInterval[].Hour] | all(. == 14))
    and ([.StartCalendarInterval[].Minute] | all(. == 0))
' "$tokscale_json" >/dev/null
jq -e '
    .Label == "dev.dotfiles.update"
    and .RunAtLoad == false
    and ([.StartCalendarInterval[].Day] == [1,16])
    and ([.StartCalendarInterval[].Hour] | all(. == 12))
    and ([.StartCalendarInterval[].Minute] | all(. == 0))
' "$dotfiles_json" >/dev/null

for source_file in \
    "$repo_dir/home/.chezmoiscripts/darwin/run_onchange_after_07-tokscale-launchd.sh.tmpl" \
    "$dotfiles_registrar"; do
    rendered="$test_home/$(basename "$source_file" .tmpl)"
    run_chezmoi "$test_home" execute-template < "$source_file" > "$rendered"
    bash -n "$rendered"
    grep -Fq 'launchctl bootstrap "gui/${uid}" "$plist"' "$rendered"
    if grep -Eqi '(last[_-]?run|state[_-]?file|cache[_-]?file)' "$rendered"; then
        echo "launchd installer contains a state-file gate: $source_file" >&2
        exit 1
    fi
done
