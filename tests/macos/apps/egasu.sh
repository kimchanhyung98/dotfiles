#!/usr/bin/env bash

set -euo pipefail

tests_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tests/lib/chezmoi-test.sh
source "$tests_root/lib/chezmoi-test.sh"

test_home="$(mktemp -d)"
test_processes=""
cleanup() {
    local test_pid
    for test_pid in $test_processes; do
        kill "$test_pid" 2>/dev/null || true
    done
    rm -rf "$test_home"
}
trap cleanup EXIT
configure_chezmoi_test_home "$test_home"

plist="$repo_dir/home/dot_config/private_egasu/egasu.plist"
config="$test_home/.config/egasu/egasu.plist"
fake_bin="$test_home/bin"
call_log="$test_home/egasu-calls.log"
test_app="$test_home/Applications/egasu.app"
info_plist="$test_home/egasu-Info.plist"
defaults_plist="$test_home/egasu-defaults.plist"

plutil -lint "$plist" >/dev/null
if grep -Eq 'providerSnapshots|"SU[A-Z]|betaUpdatesEnabled|settings.schemaVersion|access_token|refresh_token' <<<"$(plutil -p "$plist")"; then
    echo 'egasu plist contains update preferences, volatile or secret values' >&2
    exit 1
fi
/usr/libexec/PlistBuddy -c 'Print :openusage.layout.v1.metricOrderByProvider' "$plist" \
    | jq -e '.codex | index(["codex.resetWatch", "codex.rateLimitResets"]) != null' >/dev/null

mkdir -p "${config%/*}" "$fake_bin" "$test_home/Applications"
run_chezmoi "$test_home" apply --exclude=scripts "${config%/*}"
test "$(stat -f '%Lp' "${config%/*}")" = 700
cmp "$plist" "$config"
plutil -create xml1 "$info_plist"
plutil -insert CFBundleShortVersionString -string 1.0.0 "$info_plist"
plutil -insert CFBundleIdentifier -string com.kimchanhyung98.openusage "$info_plist"
plutil -create xml1 "$defaults_plist"
plutil -insert betaUpdatesEnabled -bool true "$defaults_plist"
plutil -insert SUAutomaticallyUpdate -bool false "$defaults_plist"
plutil -insert SUHasLaunchedBefore -bool true "$defaults_plist"
/usr/libexec/PlistBuddy -c 'Add :openusage.settings.schemaVersion integer 3' "$defaults_plist"

cat > "$fake_bin/command" <<'EOF'
#!/bin/bash
set -eu

command_name="${0##*/}"
printf '%s:%s\n' "$command_name" "$*" >> "$EGASU_CALL_LOG"

case "$command_name" in
    curl)
        releases=https://github.com/kimchanhyung98/egasu/releases
        test "$1 $2" = '-fsSL -o'
        if [ "$3" = /dev/null ]; then
            test "$4 $5 $6" = "-w %{url_effective} $releases/latest"
            test "$EGASU_FAILURE" != lookup || exit 1
            if [ "$EGASU_FAILURE" = tag ]; then
                printf '%s' "$releases/tag/v1.1.6-beta.1"
            else
                printf '%s' "$releases/tag/v1.1.6"
            fi
        else
            test "$4" = "$releases/download/v1.1.6/egasu-1.1.6.dmg"
            test "$EGASU_FAILURE" != download || exit 1
            touch "$3"
        fi
        ;;
    hdiutil)
        if [ "$1" = attach ]; then
            test -f "$6"
            test "$4" = -mountpoint
            test "$EGASU_FAILURE" != attach || exit 1
            mkdir -p "$5/egasu.app"
        else
            test "$1" = detach
            test "$EGASU_FAILURE" != detach || exit 1
        fi
        ;;
    ditto)
        test -d "$1"
        mkdir -p "$2/Contents/MacOS"
        cp "$EGASU_INFO_PLIST" "$2/Contents/Info.plist"
        test "$EGASU_FAILURE" != copy || exit 42
        if [ "$EGASU_FAILURE" = executable ]; then exit 0; fi
        touch "$2/Contents/MacOS/egasu"
        chmod +x "$2/Contents/MacOS/egasu"
        ;;
    codesign)
        test "$1 $2 $3" = '--verify --deep --strict'
        test "$4" = '-R=anchor apple generic and identifier "com.kimchanhyung98.openusage"'
        test -x "$5/Contents/MacOS/egasu"
        test "$EGASU_FAILURE" != signature
        ;;
    defaults)
        test "$1" = "import"
        test "$2" = "com.kimchanhyung98.openusage"
        test "$3" = "$EGASU_CONFIG"
        test "$EGASU_FAILURE" != import || exit 42
        /usr/bin/defaults import "$EGASU_DEFAULTS" "$3"
        ;;
    pkill)
        test "$1" = '-f'
        test "$2" = "^${EGASU_APP//./[.]}/Contents/MacOS/egasu([[:space:]]|$)"
        exec /usr/bin/pkill "$@"
        ;;
    killall) exit 1 ;;
    open)
        test "$1" = "-g"
        test "$2" = "$EGASU_APP"
        exit "${EGASU_OPEN_STATUS:-0}"
        ;;
esac
EOF

chmod +x "$fake_bin/command"
for command_name in curl hdiutil ditto codesign defaults pkill killall open; do
    ln -s command "$fake_bin/$command_name"
done

rendered_source="$test_home/egasu-source.sh"
rendered="$test_home/egasu.sh"
run_chezmoi "$test_home" execute-template \
    < "$repo_dir/home/.chezmoiscripts/darwin/run_onchange_after_09-egasu.sh.tmpl" \
    > "$rendered_source"
sed "s|app=\"/Applications/egasu.app\"|app=\"$test_app\"|" "$rendered_source" > "$rendered"

bash -n "$rendered"

run_installer() {
    if [ "$#" -eq 0 ]; then
        set -- bash "$rendered"
    fi
    EGASU_FAILURE="${EGASU_FAILURE:-}" \
    EGASU_CALL_LOG="$call_log" \
    EGASU_INFO_PLIST="$info_plist" \
    EGASU_CONFIG="$config" \
    EGASU_APP="$test_app" \
    EGASU_DEFAULTS="$defaults_plist" \
    HOME="$test_home" \
    XDG_CONFIG_HOME="$test_home/.config" \
    PATH="$fake_bin:$PATH" \
        "$@"
}

for failure in lookup tag download attach copy bundle executable signature; do
    : > "$call_log"
    if [ "$failure" = bundle ]; then
        plutil -replace CFBundleIdentifier -string com.example.invalid "$info_plist"
    fi
    if EGASU_FAILURE="$failure" run_installer > "$test_home/failure.log" 2>&1; then
        echo "Failed $failure must fail the hook for retry" >&2
        exit 1
    fi
    plutil -replace CFBundleIdentifier -string com.kimchanhyung98.openusage "$info_plist"
    grep -Fq 'retry with chezmoi apply' "$test_home/failure.log"
    test ! -e "$test_app"
    test -z "$(find "$test_home/Applications" -name '.egasu-install.*' -print)"
    test "$(grep -c '^curl:.*releases/latest$' "$call_log")" -eq 1
    case "$failure" in
        copy|bundle|executable|signature) grep -q '^hdiutil:detach ' "$call_log" ;;
        *) if grep -q '^hdiutil:detach ' "$call_log"; then exit 1; fi ;;
    esac
    if grep -Eq '^(defaults|pkill|killall|open):' "$call_log"; then
        echo 'Installation failure changed settings or processes' >&2
        exit 1
    fi
done

# bundle ID가 같은 이전 이름의 앱은 인앱 업데이트가 egasu로 바꾸므로 따로 설치하지 않는다.
legacy_app="$test_home/Applications/OpenUsage.app"
mkdir -p "$legacy_app/Contents"
cp "$info_plist" "$legacy_app/Contents/Info.plist"
: > "$call_log"
run_installer > "$test_home/legacy-run.log" 2>&1
grep -Fq '[egasu] legacy OpenUsage.app found' "$test_home/legacy-run.log"
test ! -e "$test_app"
if grep -Eq '^(curl|hdiutil|ditto|codesign|pkill|killall|open):' "$call_log"; then
    echo 'egasu was installed or launched next to a legacy OpenUsage app' >&2
    exit 1
fi
grep -q '^defaults:import ' "$call_log"
# bundle ID가 다른 OpenUsage 앱은 별개의 앱이므로 설치를 막지 않는다.
plutil -replace CFBundleIdentifier -string com.robinebers.openusage "$legacy_app/Contents/Info.plist"

: > "$call_log"
EGASU_OPEN_STATUS=1 run_installer > "$test_home/first-run.log" 2>&1

test -d "$test_app"
test -x "$test_app/Contents/MacOS/egasu"
test "$(grep -c '^curl:.*releases/download/' "$call_log")" -eq 1
grep -q '^codesign:' "$call_log"
grep -q '^hdiutil:detach ' "$call_log"
grep -Fq 'defaults:import com.kimchanhyung98.openusage' "$call_log"
grep -Fq "open:-g $test_app" "$call_log"
grep -Fq '[egasu][warning] installed but could not launch automatically' "$test_home/first-run.log"

printf 'installed app\n' > "$test_app/preserved"
for installed_version in 0.1.0 1.0.0 2.0.0-beta.1; do
    plutil -replace CFBundleShortVersionString -string "$installed_version" "$test_app/Contents/Info.plist"
    : > "$call_log"
    run_installer > "$test_home/existing-run.log" 2>&1
    grep -Fq '[egasu] already installed; updates are managed in-app' "$test_home/existing-run.log"
    if grep -Eq '^(curl|hdiutil|ditto|codesign):' "$call_log"; then
        echo 'egasu checked or replaced an existing installation' >&2
        exit 1
    fi
    grep -Fq "open:-g $test_app" "$call_log"
    test "$(plutil -extract CFBundleShortVersionString raw -o - "$test_app/Contents/Info.plist")" = "$installed_version"
    test "$(cat "$test_app/preserved")" = 'installed app'
    test "$(plutil -extract betaUpdatesEnabled raw -o - "$defaults_plist")" = true
    test "$(plutil -extract SUAutomaticallyUpdate raw -o - "$defaults_plist")" = false
    test "$(plutil -extract SUHasLaunchedBefore raw -o - "$defaults_plist")" = true
    test "$(/usr/libexec/PlistBuddy -c 'Print :openusage.settings.schemaVersion' "$defaults_plist")" = 3
done

rm -rf "$test_app"
fixture_source="$test_home/egasu-source"
mkdir -p "$fixture_source"
fixture_script="$fixture_source/run_onchange_after_09-egasu.sh"
cp "$rendered" "$fixture_script"
apply_egasu() {
    run_installer chezmoi --source "$fixture_source" --destination "$test_home" \
        --persistent-state "$test_home/egasu-state.boltdb" --refresh-externals=never apply --no-tty
}
if EGASU_FAILURE=download apply_egasu > "$test_home/retry.log" 2>&1; then exit 1; fi
grep -Fq 'retry with chezmoi apply' "$test_home/retry.log"
: > "$call_log"
apply_egasu > "$test_home/first-apply.log" 2>&1
test -x "$test_app/Contents/MacOS/egasu"
test "$(grep -c '^curl:.*releases/download/' "$call_log")" -eq 1
: > "$call_log"
apply_egasu > "$test_home/repeated-apply.log" 2>&1
test ! -s "$call_log"
printf '\n# fixture source change\n' >> "$fixture_script"
apply_egasu > "$test_home/changed-apply.log" 2>&1
grep -q '^defaults:import com.kimchanhyung98.openusage ' "$call_log"
if grep -Eq '^(curl|hdiutil|ditto|codesign):' "$call_log"; then exit 1; fi

: > "$call_log"
plutil -replace CFBundleIdentifier -string com.example.invalid "$test_app/Contents/Info.plist"
run_installer > "$test_home/wrong-bundle.log" 2>&1
grep -Fq 'unexpected bundle ID' "$test_home/wrong-bundle.log"
test ! -s "$call_log"
cp "$info_plist" "$test_app/Contents/Info.plist"
chmod -x "$test_app/Contents/MacOS/egasu"
if run_installer > "$test_home/broken.log" 2>&1; then exit 1; fi
grep -Fq 'missing executable' "$test_home/broken.log"
test ! -s "$call_log"
chmod +x "$test_app/Contents/MacOS/egasu"

dev_app="$test_home/dist/egasu.app"
bash -c 'exec -a "$1/Contents/MacOS/egasu" /bin/sleep 60' _ "$test_app" &
installed_pid=$!
test_processes="$installed_pid"
bash -c 'exec -a "$1/Contents/MacOS/egasu" /bin/sleep 60' _ "$dev_app" &
dev_pid=$!
test_processes="$test_processes $dev_pid"
for _attempt in {1..20}; do
    if /usr/bin/pgrep -f "^${test_app//./[.]}/Contents/MacOS/egasu 60$" >/dev/null; then
        break
    fi
    sleep 0.05
done
/usr/bin/pgrep -f "^${test_app//./[.]}/Contents/MacOS/egasu 60$" >/dev/null
: > "$call_log"
status=0
EGASU_FAILURE=import run_installer > "$test_home/process-run.log" 2>&1 || status=$?
test "$status" -eq 42
grep -q '^pkill:' "$call_log"
grep -Fq "open:-g $test_app" "$call_log"
if wait "$installed_pid" 2>/dev/null; then
    echo 'egasu setup did not stop the installed app process' >&2
    exit 1
fi
test_processes="$dev_pid"
kill -0 "$dev_pid"
kill "$dev_pid"
wait "$dev_pid" 2>/dev/null || true
test_processes=""

# 분리되지 않은 볼륨을 포함하는 임시 디렉터리는 삭제하지 않는다.
rm -rf "$test_app"
EGASU_FAILURE=detach run_installer > "$test_home/detach.log" 2>&1
grep -Fq '[egasu][warning] could not detach' "$test_home/detach.log"
test -d "$test_app"
test -n "$(find "$test_home/Applications" -path '*/.egasu-install.*/mnt/egasu.app' -print)"
