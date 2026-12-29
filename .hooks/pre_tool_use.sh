#!/usr/bin/env bash
set -euo pipefail

deny() {
    jq -cn --arg message "$1 차단. 사용자의 명시적 승인 후 셸 명령 앞에 USER_APPROVED=1을 붙여 재시도하세요." '{
        systemMessage: $message,
        hookSpecificOutput: {
            hookEventName: "PreToolUse",
            permissionDecision: "deny",
            permissionDecisionReason: $message
        }
    }'
    exit 0
}

check_command() {
    local cmd=$1
    local push='^git( (-[cC] [^ ]+|--[^ ]+))* push( |$)'
    local preview=' (--dry-run|--help|-h)( |$)'
    local prefix="--prefix[ =](\"[^\"]*\"|'[^']*'|[^ ]+)"
    local node="^(npm|pnpm|yarn) (($prefix|-[^ ]+) )*(install|instal|i|add)( |$)"
    local pip='^((python3?|py) -m )?pip3? install '
    local install='^((cargo|brew|gem|go|pipx|uv tool) install|yarn global add)( |$)'
    local privileged='^(sudo|doas|su|dd|mkfs([.][^ ]*)?|diskutil erase)( |$)'
    local change='^((chmod|chown) .*(-R|--recursive)|rm .*(-[a-zA-Z]*[rRf]|--recursive|--force))'
    local end="([ '\"]|$)"
    local protected="(~|\\\$HOME|/(etc|usr|bin|sbin|System|Library|Applications|opt))"
    local redirect="> *['\"]?(/$end|$protected(/|$end))"
    local target=" ['\"]?(/$end|($protected|/var)(/|$end))"

    if [[ $cmd =~ $redirect || ( $cmd =~ $change && $cmd =~ $target ) ]]; then
        deny '홈·시스템 경로 변경'
    fi
    if [[ $cmd =~ $privileged && ! $cmd =~ ^[^[:space:]]+[[:space:]](--help|--version|-V)$ ]]; then
        deny '관리자 권한·디스크 작업'
    fi
    if [[ $cmd =~ $preview ]]; then return; fi
    if [[ $cmd =~ $push && " $cmd " != *' -n '* ]]; then
        deny 'Git 푸시'
    fi
    if [[ " $cmd " == *' --list '* ]]; then return; fi
    if [[ $cmd =~ $install ]] ||
       [[ $cmd =~ $node && $cmd =~ [[:space:]](-g|--global)([[:space:]]|$) ]] ||
       [[ $cmd =~ $pip && $cmd =~ [[:space:]](--user|--break-system-packages)([[:space:]]|$) ]]; then
        deny '전역 설치'
    fi
}

check_pipeline() {
    local cmd download=false
    local shell='^(sudo )?(/[^ ]*/)?(sh|bash|zsh|fish)( |$)'
    local -a commands
    IFS='|' read -ra commands <<< "$1"
    for cmd in "${commands[@]}"; do
        cmd=${cmd# }
        cmd=${cmd% }
        if [[ $download == true && $cmd =~ $shell ]]; then
            deny '원격 스크립트 즉시 실행'
        fi
        download=false
        if [[ $cmd =~ ^(curl|wget)[[:space:]] ]]; then download=true; fi
        check_command "$cmd"
    done
}

check_path() {
    local path=$1 full=$1 suffix='' link
    local internal='(^|/)(node_modules|vendor|\.venv|venv|__pycache__|\.git)(/|$)'
    [[ $full == /* ]] || full="$cwd/$full"
    if [[ -L $full ]]; then
        link=$(readlink "$full")
        [[ $link == /* ]] || link="${full%/*}/$link"
        full=$link
    fi
    # 새 파일은 이미 존재하는 상위 디렉터리까지 물리 경로를 확인한다.
    while [[ ! -d $full && $full != / ]]; do
        suffix="/${full##*/}$suffix"
        full=${full%/*}
        full=${full:-/}
    done
    cd -P -- "$full"
    full="${PWD%/}$suffix"
    if [[ $tool != NotebookEdit && ( $path =~ $internal || $full =~ $internal ) ]]; then
        deny "내부 경로 편집($path)"
    fi
    case "$full" in
        "$parent"/*/*|/tmp/*|/private/tmp/*|/var/folders/*|/private/var/folders/*) ;;
        *) deny "범위 밖 편집($path)" ;;
    esac
}

# 입력은 한 번만 읽고, 승인 표시는 해당 파이프라인에만 적용한다.
input=$(jq -r --arg cwd "$PWD" '
    .tool_name as $tool | $tool, (.cwd // $cwd),
    (.tool_input |
        if $tool == "Bash" then
            .command
            | gsub("(?<q>\u0027[^\u0027]*\u0027|\"(?:[^\"\\\\]|\\\\.)*\")|(?:^|[ \t])#[^\n]*";
                   (.q // "") | gsub("[;&|>\n]"; " "))
            | gsub("\\\\\n"; "")
            | gsub("\\|[ \t\n]+"; "|")
            | gsub("[ \t]{2,}|\t"; " ")
            | splits("[;&\n]+|\\|\\|")
            | sub("^ "; "")
            | select(startswith("USER_APPROVED=1 ") | not)
            | gsub("(?<start>^|\\| ?)(?:(?:command|env|USER_APPROVED=[^ ]+) |/[^ ]*/)+"; .start)
        else
            .. |
            (objects | to_entries[] | select(.key | test("(^|_)path$|^file(name)?$"; "i")) | .value | strings),
            (strings | select($tool == "apply_patch") |
                capture("(?:^|\n)(?:\\*\\*\\* (?:(?:Add|Update|Delete) File|Move to): |--- a/|\\+\\+\\+ b/)(?<path>[^\n]+)"; "g").path)
        end)
')
exec <<< "$input"
IFS= read -r tool
IFS= read -r cwd
if [[ $tool != Bash ]]; then
    [[ $cwd == /* ]] || cwd="$PWD/$cwd"
    cd -P -- "${BASH_SOURCE[0]%/*}/../.."
    parent=$PWD
fi
while IFS= read -r line; do
    [[ -n $line ]] || continue
    if [[ $tool == Bash ]]; then
        check_pipeline "$line"
    else
        check_path "$line"
    fi
done
